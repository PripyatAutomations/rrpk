#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .last-good.sh
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
mkdir -p "$root/deb"
make_deb() {
    local name=$1 version=$2 stage
    stage=$(mktemp -d "$root/package.XXXXXX")
    mkdir -p "$stage/DEBIAN"
    cat > "$stage/DEBIAN/control" <<EOF
Package: $name
Version: $version
Architecture: all
Maintainer: CI <ci@example.invalid>
Description: Local rollback fixture
EOF
    dpkg-deb --build "$stage" "$root/deb/${name}_${version}_all.deb" >/dev/null
    rm -rf -- "$stage"
}
fail() { echo "FAIL: $*" >&2; exit 1; }
make_deb rrpk-fixture 1.0
make_deb rrpk-fixture-other 1.0
printf 'stale\n' > "$root/deb/obsolete_0_all.deb"
rrpk_finalize_debs "$root" rrpk-fixture_1.0_all.deb rrpk-fixture-other_1.0_all.deb
[[ ! -e $root/deb/obsolete_0_all.deb ]] || fail "stale package survived"
rrpk_last_good_backup "$root"
[[ -f $root/last-good/rrpk-fixture_1.0_all.deb ]] || fail "first backup missing"
[[ -f $root/last-good/rrpk-fixture-other_1.0_all.deb ]] || fail "second backup missing"
rrpk_last_good_read_manifest "$root/last-good" "$root/last-good/SHA256SUMS" ||
    fail "first backup invalid"

# Simulate a failing build: it invalidates the success marker, then leaves
# only a partial new Debian package set. This MUST NOT alter last-good.
rm "$root/deb/.rrpk-good.sha256"
make_deb rrpk-fixture 2.0
rrpk_last_good_backup "$root"
[[ -f $root/last-good/rrpk-fixture_1.0_all.deb ]] ||
    fail "partial build overwrote rollback snapshot"
[[ ! -f $root/last-good/rrpk-fixture_2.0_all.deb ]] ||
    fail "partial build entered rollback snapshot"

# Complete the new build. Only its packages remain in deb/, and last-good
# still holds the previous successful version for recovery.
rrpk_finalize_debs "$root" rrpk-fixture_2.0_all.deb
[[ -f $root/deb/rrpk-fixture_2.0_all.deb ]] || fail "new package missing"
[[ ! -f $root/deb/rrpk-fixture_1.0_all.deb ]] || fail "old package not pruned"
[[ ! -f $root/deb/rrpk-fixture-other_1.0_all.deb ]] ||
    fail "old unused package not pruned"
[[ -f $root/last-good/rrpk-fixture_1.0_all.deb ]] ||
    fail "last-good changed during successful build"

# The NEXT build rotates last-good exactly once to the immediately previous
# successful build.
rrpk_last_good_backup "$root"
[[ -f $root/last-good/rrpk-fixture_2.0_all.deb ]] ||
    fail "snapshot did not rotate"
[[ ! -e $root/last-good/rrpk-fixture_1.0_all.deb ]] ||
    fail "extra old build remains in last-good"
[[ $(find "$root/last-good" -maxdepth 1 -name '*.deb' | wc -l) -eq 1 ]] ||
    fail "last-good has multiple versions"
[[ -z $(find "$root" -maxdepth 1 -name '.last-good.*' -print) ]] ||
    fail "temporary rollback folders remain"

# Never promote a corrupted success manifest.
printf tamper >> "$root/deb/rrpk-fixture_2.0_all.deb"
rrpk_last_good_backup "$root"
rrpk_last_good_read_manifest "$root/last-good" "$root/last-good/SHA256SUMS" ||
    fail "corruption damaged previous rollback"
echo "PASS: one last-good, failure isolation, verified rotation and stale .deb pruning"
