#!/usr/bin/env bash
# Publish coordinated, immutable source collections. Never stage source edits.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
. .modules
. tools/source-refs.sh
action=${1:-help}; shift || :
dry=false
build=true
bump=--patch
scope_seen=false
usage() {
    cat <<'EOF'
Usage:
  ./toolkit.sh daily [--dry-run] [--no-build]
  ./toolkit.sh release [--patch|--minor|--major] [--dry-run] [--no-build]

Daily: publish clean checked-out source commits as YYYYMMDD.NN-daily
branches and a shipped, pinned collection. Release: fast-forward every
versioned source main to the checked-out commit, then bump and publish
each source release and a pinned release-vX.Y.Z collection. rrpk stays
on master. Both commands dispatch the Debian bundle workflow by default.
Use toolkit push to commit source changes first. No forced updates or
automatic conflict resolution. Multi-repository publication is not atomic.
EOF
}
[[ $action == daily || $action == release ]] || { usage; exit 2; }
while (($#)); do
    case $1 in
        --dry-run) dry=true ;;
        --no-build) build=false ;;
        --patch|--minor|--major)
            [[ $action == release && $scope_seen == false ]] || { usage >&2; exit 2; }
            scope_seen=true; bump=$1 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done
die() { echo "rrpk publish: $*" >&2; exit 1; }
check_origin() {
    local dir=$1 module=$2 origin
    origin=$(git -C "$dir" remote get-url origin)
    case "$origin" in
        "https://github.com/PripyatAutomations/$module"|"https://github.com/PripyatAutomations/$module.git"|\
        "git@github.com:PripyatAutomations/$module"|"git@github.com:PripyatAutomations/$module.git"|\
        "ssh://git@github.com/PripyatAutomations/$module"|"ssh://git@github.com/PripyatAutomations/$module.git") ;;
        *) die "unexpected origin for $module: $origin" ;;
    esac
}
clean() {
    [[ -z $(git -C "$1" status --porcelain --ignore-submodules=none) ]] || die "dirty checkout: $1"
}
remote_ref() {
    git -C "$1" ls-remote origin "$2" | awk '{print $1}'
}
check_origin . rrpk
clean .
[[ $(git branch --show-current) == master ]] || die "rrpk must be on master"
[[ $(git rev-parse HEAD) == "$(remote_ref . refs/heads/master)" ]] || die "update/push rrpk master first"
if [[ $action == release || $build == true ]]; then
    command -v gh >/dev/null || die "GitHub CLI required"
    gh auth status >/dev/null || die "authenticate gh first"
fi

declare -A heads=() mains=() tags=()
read -r -a modules <<< "$SOURCES"
# Test fixtures are optional and not version-bumped. Pin the remote main
# revision if absent locally; if present, use its committed checkout.
if [[ -n ${TESTDATA_BUILD:-} ]]; then
    modules+=("$TESTDATA_BUILD")
fi
for module in "${modules[@]}"; do
    dir=src/$module
    if [[ $module == "$TESTDATA_BUILD" && ! -e $dir/.git ]]; then
        # No local checkout: use the exact remote testdata commit, not a
        # moving default in the generated manifest. No branch created here.
        heads[$module]=$(git ls-remote "https://github.com/PripyatAutomations/$module" refs/heads/main | awk '{print $1}')
        [[ ${heads[$module]} =~ ^[a-f0-9]{40}$ ]] || die "cannot resolve testdata main"
        continue
    fi
    [[ -e $dir/.git ]] || die "missing checkout $dir (fetch collection first)"
    check_origin "$dir" "$module"
    clean "$dir"
    heads[$module]=$(git -C "$dir" rev-parse HEAD)
    if [[ $action == release && $module != "$TESTDATA_BUILD" ]]; then
        # Unshallow when necessary: promotion needs a real ancestry proof.
        fetch_args=()
        [[ $(git -C "$dir" rev-parse --is-shallow-repository) != true ]] || fetch_args+=(--unshallow)
        git -C "$dir" fetch --no-tags "${fetch_args[@]}" origin '+refs/heads/main:refs/remotes/origin/main'
        mains[$module]=$(git -C "$dir" rev-parse refs/remotes/origin/main)
        git -C "$dir" merge-base --is-ancestor "${mains[$module]}" "${heads[$module]}" ||
            die "$module does not include remote main; merge main into your development branch first"
        if git -C "$dir" show-ref --verify --quiet refs/heads/main; then
            git -C "$dir" merge-base --is-ancestor refs/heads/main "${heads[$module]}" ||
                die "$module has a divergent local main"
        fi
        [[ -f $dir/tools/bump-version.sh ]] || die "missing bump script for $module"
        (cd "$dir" && bash tools/bump-version.sh "$bump" --dry-run)
        version=$(tr -d '[:space:]' < "$dir/.version")
        [[ $version =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)(-rc[0-9]+)?$ ]] || die "invalid version $module: $version"
        major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]} patch=${BASH_REMATCH[3]}
        case $bump in
            --major) next="$((10#$major+1)).0.0" ;;
            --minor) next="$((10#$major)).$((10#$minor+1)).0" ;;
            *) next="$((10#$major)).$((10#$minor)).$((10#$patch+1))" ;;
        esac
        tags[$module]=v$next
        [[ -z $(remote_ref "$dir" "refs/tags/v$next") ]] || die "$module tag v$next exists"
        ! git -C "$dir" show-ref --verify --quiet "refs/tags/v$next" || die "$module local tag v$next exists"
    fi
done

if [[ $action == daily ]]; then
    day=$(date +%Y%m%d)
    name=
    for seq in {01..99}; do
        candidate="$day.$seq-daily"
        [[ ! -e collections/$candidate.refs && ! -e .rrpk-collections/$candidate.refs ]] || continue
        [[ -z $(remote_ref . "refs/tags/$candidate") ]] || continue
        occupied=false
        for module in "${modules[@]}"; do
            [[ -e src/$module/.git ]] || continue
            [[ -z $(remote_ref "src/$module" "refs/heads/$candidate") ]] || occupied=true
        done
        if ! $occupied; then name=$candidate; break; fi
    done
    [[ -n $name ]] || die "no daily sequence available"
    publish_tag=$name
else
    publish_tag=${tags[rustyrig-client]}
    name=release-$publish_tag
    [[ ! -e collections/$name.refs && ! -e .rrpk-collections/$name.refs ]] || die "collection $name exists"
    [[ -z $(remote_ref . "refs/tags/$publish_tag") ]] || die "rrpk tag $publish_tag exists"
fi
printf '%s collection: %s\n' "$action" "$name"
for module in "${modules[@]}"; do
    printf '  %-24s %s %s\n' "$module" "${heads[$module]}" "${tags[$module]:-}"
done
$dry && exit 0

# All validation precedes publication. Concurrent changes can still cause
# a push to fail; existing published refs are never reset or deleted.
if [[ $action == daily ]]; then
    for module in "${modules[@]}"; do
        [[ -e src/$module/.git ]] || continue
        # Empty expected value is a create-only lease. Existing branches
        # cannot be overwritten, even by a racing fast-forward writer.
        git -C "src/$module" push --force-with-lease="refs/heads/$name:" origin "${heads[$module]}:refs/heads/$name"
    done
else
    for module in "${modules[@]}"; do
        [[ $module != "$TESTDATA_BUILD" ]] || continue
        dir=src/$module
        git -C "$dir" push origin "${heads[$module]}:refs/heads/main"
        git -C "$dir" fetch --no-tags origin '+refs/heads/main:refs/remotes/origin/main'
        [[ $(git -C "$dir" rev-parse refs/remotes/origin/main) == "${heads[$module]}" ]] ||
            die "$module main changed concurrently"
        if git -C "$dir" show-ref --verify --quiet refs/heads/main; then
            git -C "$dir" switch main
            git -C "$dir" merge --ff-only "${heads[$module]}"
        else
            git -C "$dir" switch -c main "${heads[$module]}"
        fi
        rrpk_track_branch "$dir" main
        git -C "$dir" submodule update --init --recursive
    done
    # Bump performs its own complete preflight and publishes source releases.
    bash tools/bump-version.sh "$bump"
    for module in "${modules[@]}"; do
        [[ $module != "$TESTDATA_BUILD" ]] || continue
        heads[$module]=$(git -C "src/$module" rev-parse HEAD)
    done
fi
mkdir -p collections
{
    printf '# %s: exact source commits; do not edit published snapshots.\n' "$name"
    for module in "${modules[@]}"; do
        printf '%s commit %s\n' "$module" "${heads[$module]}"
    done
} > "collections/$name.refs"
git add -- "collections/$name.refs"
git commit -m "Publish source collection $name" -- "collections/$name.refs"
git push origin HEAD:refs/heads/master
if $build; then
    gh workflow run release-debs.yml --repo PripyatAutomations/rrpk --ref master \
        -f collection="$name" -f release_tag="$publish_tag" -f rrpk_commit="$(git rev-parse HEAD)"
fi
echo "Published $name. Build it with ./toolkit.sh -c $name -j8"
