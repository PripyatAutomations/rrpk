#!/usr/bin/env bash
# Focused source-update safety regression (no package builds).
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# A malformed duplicate function once blocked the entire installer at source.
bash -n "$root/scripts/source-git-safety.sh"
. "$root/scripts/source-git-safety.sh"
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
repo="$scratch/source"
mkdir -p "$repo/debian"
git -C "$scratch" init -q source
git -C "$repo" config user.email rrpk-test@example.invalid
git -C "$repo" config user.name rrpk-test
cat > "$repo/debian/changelog" <<'CHANGELOG'
rustyrig-client (1.2.1~pre1) unstable; urgency=medium

  * Important release note.

 -- RustyRig <test@example.invalid>  Thu, 31 Dec 2026 12:00:00 +0000
CHANGELOG
git -C "$repo" add debian/changelog
git -C "$repo" commit -qm baseline
baseline=$(git -C "$repo" rev-parse HEAD)
# A crash during packaging leaves only the generated +rN in the first line.
sed -i '1s/1.2.1~pre1/1.2.1~pre1+r7/' "$repo/debian/changelog"
rrpk_recover_build_changelog "$repo"
git -C "$repo" diff --exit-code -- debian/changelog
[[ -f "$repo/.git/rrpk-recovered-changelog" ]]
grep -q '1.2.1~pre1+r7' "$repo/.git/rrpk-recovered-changelog"
# Actual release note edits are never automatically rewritten.
sed -i '1s/1.2.1~pre1/1.2.1~pre1+r8/' "$repo/debian/changelog"
sed -i 's/Important release note/Intentional local edit/' "$repo/debian/changelog"
rrpk_recover_build_changelog "$repo"
grep -q 'Intentional local edit' "$repo/debian/changelog"
git -C "$repo" restore -- debian/changelog
# Staged files are also protected, even with generated-looking versions.
sed -i '1s/1.2.1~pre1/1.2.1~pre1+r9/' "$repo/debian/changelog"
git -C "$repo" add debian/changelog
rrpk_recover_build_changelog "$repo"
git -C "$repo" diff --cached --quiet -- debian/changelog && exit 1
git -C "$repo" reset -q HEAD -- debian/changelog
git -C "$repo" restore -- debian/changelog
[[ $(git -C "$repo" rev-parse HEAD) == "$baseline" ]]
echo 'PASS: generated changelog restored; local and staged edits protected'
