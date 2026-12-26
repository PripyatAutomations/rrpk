#!/usr/bin/env bash
# Resolve immutable coordinated manifests from rrpk's remote tags.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
. .modules
. scripts/source-refs.sh
remote=https://github.com/PripyatAutomations/rrpk.git
requested=${1:-}
[[ $# == 1 ]] || { echo "Usage: select-published.sh daily|release|YYYYMMDD.NN-daily|vX.Y.Z" >&2; exit 2; }
declare -A tags=() passed=() tag_refs=()
case "$requested" in
    daily) pattern='refs/tags/*-daily' ;;
    release) pattern='refs/tags/v*' ;;
    *) if [[ $requested =~ ^[0-9]{8}\.[0-9]{2}-daily$ ]]; then
           pattern="refs/tags/$requested"
       elif [[ $requested =~ ^(release-)?v[0-9]+\\.[0-9]+\\.[0-9]+(-rc[0-9]+)?$ ]]; then
           pattern="refs/tags/${requested#release-}"
       else
           echo "Invalid published collection: $requested" >&2
           exit 2
       fi ;;
esac
patterns=("$pattern")
if [[ $requested =~ ^[0-9]{8}\.[0-9]{2}-daily$ ]]; then
    patterns+=("refs/tags/ci-passed-$requested")
fi
refs=$(git ls-remote --tags --refs "$remote" "${patterns[@]}")
while read -r sha ref extra; do
    [[ $sha =~ ^[a-f0-9]{40}$ && -z $extra && $ref == refs/tags/* ]] || continue
    tag=${ref#refs/tags/}
    if [[ $tag =~ ^ci-passed-([0-9]{8}\.[0-9]{2}-daily)$ ]]; then
        daytag=${BASH_REMATCH[1]}
        tags[$daytag]=$sha
        passed[$daytag]=1
        tag_refs[$daytag]=$tag
    elif [[ $tag =~ ^[0-9]{8}\.[0-9]{2}-daily$ || $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-rc[0-9]+)?$ ]]; then
        if [[ -z ${passed[$tag]:-} ]]; then
            tags[$tag]=$sha
            tag_refs[$tag]=$tag
        fi
    fi
done <<< "$refs"
(( ${#tags[@]} > 0 )) || { echo "No published $requested tags found." >&2; exit 1; }
mapfile -t names < <(printf '%s\n' "${!tags[@]}" | LC_ALL=C sort -Vr)
# Prefer immutable CI-passed refs created only after the Debian bundle,
# regression tests, source manifest and artifact uploads all succeed. A daily
# Git tag or a successful compile by itself is not sufficient.
if [[ $requested == daily || $requested =~ ^[0-9]{8}\.[0-9]{2}-daily$ ]]; then
    tested=()
    for item in "${names[@]}"; do
        [[ ${passed[$item]:-} != 1 ]] || tested+=("$item")
    done
    if (("${#tested[@]}")); then
        names=("${tested[@]}")
    else
        # Older releases predate CI-passed refs; accept only releases with
        # a matching package archive, checksum and pinned SOURCE-REFS.
    if ! command -v python3 >/dev/null; then
        echo "Selecting packaged daily builds requires python3." >&2
        exit 2
    fi
    if [[ ${RRPK_TEST_MODE:-0} == 1 && -n ${RRPK_TEST_RELEASES_JSON:-} ]]; then
        releases=$(cat -- "$RRPK_TEST_RELEASES_JSON") || exit
    else
        if ! command -v curl >/dev/null; then
            echo "Selecting packaged daily builds requires curl (HTTP client)." >&2
            exit 2
        fi
        releases=$(curl --fail --silent --show-error --location --max-time 20 \
            --header 'Accept: application/vnd.github+json' \
            'https://api.github.com/repos/PripyatAutomations/rrpk/releases?per_page=100') || {
            echo "Unable to verify published daily package assets; not selecting an unverified tag." >&2
            exit 1
        }
    fi
    published=$(python3 scripts/verified-daily-releases.py <<< "$releases") || exit
    valid=()
    for item in "${names[@]}"; do
        if grep -Fxq -- "$item" <<< "$published"; then
            valid+=("$item")
        fi
    done
    names=("${valid[@]}")
    (("${#names[@]}")) || {
        echo "No CI-passed daily ref or published daily release with verified assets exists." >&2
        exit 1
    }
    fi
fi
tag=${names[0]}
if [[ $requested == release && -t 0 ]]; then
    PS3='Select release (number): '
    select chosen in "${names[@]}"; do
        if [[ -n $chosen ]]; then tag=$chosen; break; fi
        echo "Invalid selection." >&2
    done
    [[ -n ${chosen:-} ]] || exit 1
fi
name=$tag
echo "Selecting package-tested collection $name (ref: ${tag_refs[$tag]:-$tag})" >&2
git fetch --no-tags "$remote" "refs/tags/${tag_refs[$tag]:-$tag}" >&2
expected=$(git rev-parse --verify "${tags[$tag]}^{commit}")
actual=$(git rev-parse --verify 'FETCH_HEAD^{commit}')
[[ $expected == "$actual" ]] || { echo "Published tag moved during fetch: $tag" >&2; exit 1; }
mkdir -p .rrpk-collections
tmp=$(mktemp .rrpk-collections/.published.XXXXXXXX)
trap 'rm -f -- "$tmp"' EXIT
# New releases are stored as vX.Y.Z.refs. Preserve the pre-v1.2.1
# release-vX.Y.Z spelling when reading historical immutable tag objects.
if ! git show "$actual:collections/$name.refs" > "$tmp" 2>/dev/null; then
    if [[ $tag == v* ]] &&
       git show "$actual:collections/release-$tag.refs" > "$tmp" 2>/dev/null; then
        name=release-$tag
    else
        echo "Tag $tag has no coordinated source manifest; choose another published collection." >&2
        exit 1
    fi
fi
declare -A kinds=() values=()
rrpk_collection_load "$tmp" >&2
for module in $SOURCES $TESTDATA_BUILD; do
    [[ ${kinds[$module]:-} == commit ]] || { echo "$name lacks pinned $module" >&2; exit 1; }
done
dest=".rrpk-collections/$name.refs"
for existing in "$dest" "collections/$name.refs"; do
    [[ ! -e $existing ]] || cmp -s "$tmp" "$existing" || {
        echo "Conflicting local collection $name ($existing)" >&2; exit 1;
    }
done
if [[ ! -e $dest ]]; then
    mv -- "$tmp" "$dest"
fi
printf '%s\n' "$name"
