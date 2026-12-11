#!/usr/bin/env bash
# Real Git repositories, no network or changes to user Git settings.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export GIT_CONFIG_GLOBAL="$tmp/gitconfig" GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_COUNT=0
export GIT_TERMINAL_PROMPT=0
git config --global user.name 'rrpk channel fixture'
git config --global user.email 'fixture@example.invalid'
git config --global url."file://$tmp/remotes/".insteadOf https://github.com/PripyatAutomations/
mkdir -p "$tmp/remotes" "$tmp/seed/scripts" "$tmp/seed/collections"
cp "$root/scripts/"{select-published,source-refs,ci-prepare-collection}.sh "$tmp/seed/scripts/"
printf 'SOURCES="lib app"\nTESTDATA_BUILD="fixture"\n' > "$tmp/seed/.modules"
for module in lib app fixture; do
    git init -q -b main "$tmp/remotes/$module.git"
    git -C "$tmp/remotes/$module.git" commit -q --allow-empty -m initial
done
cd "$tmp/seed"
git init -q -b master
git add .
git commit -qm base
day=$(date -u +%Y%m%d)
prior=$(date -u -d yesterday +%Y%m%d)
for name in "$prior.01-daily" "$prior.02-daily" release-v1.9.0 release-v1.10.0; do
    for module in lib app fixture; do
        printf '%s commit %s\n' "$module" "$(git -C "$tmp/remotes/$module.git" rev-parse HEAD)"
    done > "collections/$name.refs"
    git add "collections/$name.refs"
    git commit -qm "$name"
    git tag -a "${name#release-}" -m "$name"
done
git clone -q --bare "$tmp/seed" "$tmp/remotes/rrpk.git"
git clone -q "$tmp/remotes/rrpk.git" "$tmp/work"
cd "$tmp/work"
[[ $(bash scripts/select-published.sh daily </dev/null) == "$prior.02-daily" ]]
[[ $(bash scripts/select-published.sh release </dev/null) == release-v1.10.0 ]]
[[ $(bash scripts/select-published.sh release-v1.9.0 </dev/null) == release-v1.9.0 ]]
[[ $(bash -c '. .modules; . scripts/source-refs.sh; rrpk_collection_file daily' </dev/null) == ".rrpk-collections/$prior.02-daily.refs" ]]
if bash scripts/select-published.sh 20000101.01-daily </dev/null; then exit 1; fi

# An untagged candidate cannot replace yesterday's last passing build.
export GITHUB_SHA=$(git rev-parse HEAD) GITHUB_OUTPUT="$tmp/outputs"
bash scripts/ci-prepare-collection.sh
. "$GITHUB_OUTPUT"
[[ $tag == "$day.01-daily" && $commit == "$(git rev-parse HEAD)" ]]
[[ -z $(git ls-remote --tags origin "refs/tags/$tag") ]]
[[ $(bash scripts/select-published.sh daily </dev/null) == "$prior.02-daily" ]]

# Transfer and publish the tested commit without advancing master.
git clone -q "$tmp/remotes/rrpk.git" "$tmp/publisher"
git -C "$tmp/publisher" bundle verify "$tmp/work/ci-snapshot/rrpk.bundle"
git -C "$tmp/publisher" fetch "$tmp/work/ci-snapshot/rrpk.bundle" refs/heads/rrpk-ci-snapshot
[[ $(git -C "$tmp/publisher" rev-parse FETCH_HEAD) == "$commit" ]]
git -C "$tmp/publisher" show "$commit:collections/$collection.refs" | cmp - ci-snapshot/SOURCE-REFS
git -C "$tmp/publisher" push origin "$commit:refs/tags/$tag"
[[ $(git ls-remote origin refs/heads/master | awk '{print $1}') == "$GITHUB_SHA" ]]
[[ $(bash scripts/select-published.sh daily </dev/null) == "$tag" ]]

# A conflicting cached manifest must not silently override a release.
printf 'bad\n' > ".rrpk-collections/$tag.refs"
if bash scripts/select-published.sh daily </dev/null; then exit 1; fi
rm ".rrpk-collections/$tag.refs"
# Another successful run on the same day uses the next sequence.
git clone -q "$tmp/remotes/rrpk.git" "$tmp/second"
cd "$tmp/second"
export GITHUB_OUTPUT="$tmp/outputs2"
bash scripts/ci-prepare-collection.sh
. "$GITHUB_OUTPUT"
[[ $tag == "$day.02-daily" ]]
[[ -z $(git ls-remote --tags origin "refs/tags/$tag") ]]
echo 'PASS: published channel selection and CI candidate publication'
