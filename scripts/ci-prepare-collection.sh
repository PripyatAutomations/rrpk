#!/usr/bin/env bash
# The candidate commit stays local until the exact checkout builds and tests.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
. .modules
. scripts/source-refs.sh
collection=${COLLECTION:-}
tag=${TAG:-}
commit=${RRPK_COMMIT:-}
die() { echo "rrpk CI: $*" >&2; exit 1; }
if [[ -z $collection && -z $tag && -z $commit ]]; then
    [[ $(git rev-parse HEAD) == "$GITHUB_SHA" ]] || die "checkout changed"
    day=$(date -u +%Y%m%d)
    existing=$(git ls-remote --tags --refs origin "refs/tags/$day.*-daily")
    for seq in {01..99}; do
        candidate="$day.$seq-daily"
        [[ ! -e collections/$candidate.refs ]] || continue
        if ! grep -Fxq "refs/tags/$candidate" <<< "$(awk '{print $2}' <<< "$existing")"; then
            tag=$candidate
            break
        fi
    done
    [[ -n $tag ]] || die "daily sequence exhausted for $day"
    collection=$tag
    mkdir -p collections
    {
        printf '# %s: exact remote default commits captured by CI (UTC).\n' "$collection"
        for module in $SOURCES $TESTDATA_BUILD; do
            sha=$(git ls-remote --exit-code "https://github.com/PripyatAutomations/$module.git" HEAD | awk '$2 == "HEAD" {print $1}')
            [[ $sha =~ ^[a-f0-9]{40}$ ]] || die "cannot resolve $module HEAD"
            printf '%s commit %s\n' "$module" "$sha"
        done
    } > "collections/$collection.refs"
    git add -- "collections/$collection.refs"
    git -c user.name='RustyRig CI' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
        commit -m "CI source collection $collection" -- "collections/$collection.refs"
    commit=$(git rev-parse HEAD)
else
    [[ -n $collection && -n $tag && $commit =~ ^[a-f0-9]{40}$ ]] || die "supply all three dispatch inputs or none"
    [[ $(git rev-parse HEAD) == "$commit" ]] || die "checkout does not match requested rrpk commit"
fi
if [[ $tag =~ ^[0-9]{8}\.[0-9]{2}-daily$ ]]; then
    [[ $collection == "$tag" ]] || die "daily tag/collection mismatch"
else
    [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-rc[0-9]+)?$ &&
       ( $collection == "$tag" || $collection == "release-$tag" ) ]] ||
        die "release tag/collection mismatch"
fi
declare -A kinds=() values=()
rrpk_collection_load "collections/$collection.refs"
for module in $SOURCES $TESTDATA_BUILD; do
    [[ ${kinds[$module]:-} == commit ]] || die "$collection lacks pinned $module"
done
# Transfer the exact candidate Git object to the write-authorized job.
# Checkout uses full history so the bundle is self-contained.
mkdir -p ci-snapshot
git branch rrpk-ci-snapshot "$commit"
git bundle create ci-snapshot/rrpk.bundle refs/heads/rrpk-ci-snapshot
git show "$commit:collections/$collection.refs" > ci-snapshot/SOURCE-REFS
{
    printf 'collection=%s\n' "$collection"
    printf 'tag=%s\n' "$tag"
    printf 'commit=%s\n' "$commit"
} >> "$GITHUB_OUTPUT"
