#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
. .modules
. tools/source-refs.sh
remote=https://github.com/PripyatAutomations/rrpk.git
refs=$(git ls-remote --tags --refs "$remote" 'refs/tags/*-daily')
mapfile -t names < <(printf '%s\n' "$refs" | awk '{sub(/^refs\/tags\//,"",$2); if ($2 ~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]\.[0-9][0-9]-daily$/) print $2}' | sort -r)
# Use Bash validation rather than relying on awk interval support.
if (( ${#names[@]} == 0 )); then
    echo "No successful daily tags found." >&2
    exit 1
fi
if [[ ! -t 0 ]]; then
    printf '%s\n' "${names[@]}" >&2
    echo "Choose an explicit collection with -c NAME." >&2
    exit 2
fi
PS3='Select daily build (number): '
select name in "${names[@]}"; do
    [[ -n $name ]] && break
    echo "Invalid selection." >&2
done
[[ -n ${name:-} ]] || exit 1
git fetch --no-tags "$remote" "refs/tags/$name" >&2
mkdir -p .rrpk-collections
tmp=$(mktemp .rrpk-collections/.daily.XXXXXXXX)
trap 'rm -f -- "$tmp"' EXIT
git show "FETCH_HEAD:collections/$name.refs" > "$tmp"
declare -A kinds=() values=()
rrpk_collection_load "$tmp" >&2
for module in $SOURCES $TESTDATA_BUILD; do
    [[ ${kinds[$module]:-} == commit ]] || { echo "Daily $name lacks pinned $module" >&2; exit 1; }
done
dest=".rrpk-collections/$name.refs"
if [[ -e $dest ]]; then
    cmp -s "$tmp" "$dest" || { echo "Conflicting local collection $name" >&2; exit 1; }
else
    mv -- "$tmp" "$dest"
fi
printf '%s\n' "$name"
