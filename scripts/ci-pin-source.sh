#!/usr/bin/env bash
# Enforce immutable source collection across release runners.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
module=${1:?Usage: ci-pin-source.sh REPO}
. .modules
. scripts/source-collection-defs.sh
rrpk_module_ok "$module" || { rrpk_ref_error "Unknown source module: $module"; exit 2; }
collection=${RRPK_RELEASE_COLLECTION:?RRPK_RELEASE_COLLECTION required}
[[ $module =~ ^[a-zA-Z0-9_-]+$ && $collection =~ ^[a-zA-Z0-9._-]+$ ]] || exit 2
file="collections/$collection.refs"
[[ -f $file ]] || { echo "Missing pinned source collection: $file" >&2; exit 2; }
sha=$(awk -v module="$module" '$1==module && $2=="commit" && $3 ~ /^[0-9a-f]{40}$/ {print $3}' "$file")
[[ $sha =~ ^[a-f0-9]{40}$ ]] || { echo "No pinned SHA for $module in $file" >&2; exit 2; }
dir="src/$module"
if [[ ! -d $dir/.git ]]; then
  git clone --filter=blob:none "https://github.com/PripyatAutomations/$module.git" "$dir"
fi
if ! git -C "$dir" cat-file -e "$sha^{commit}" 2>/dev/null; then
  git -C "$dir" fetch --no-tags origin "$sha"
fi
git -C "$dir" checkout --detach "$sha"
[[ $(git -C "$dir" rev-parse HEAD) == "$sha" ]] || exit 1
echo "Pinned $module to $sha"
