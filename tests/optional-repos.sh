#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash -n fetch-all.sh
bash -n update-all.sh
bash -n build-debs.sh
bash -n build-nopkg.sh
bash -n cleanup.sh
bash -n test-all.sh
bash -n .modules
. .modules

[[ "$BUILD" == "librustyaxe librrprotocol callsign-lookup rustyrig-fw" ]]
[[ " $SOURCES " == *" rustyrig-modems-gpl3 "* ]]
[[ " $SOURCES " == *" rustyrig-testdata "* ]]
[[ " $OPTIONAL_BUILD " == *" rustyrig-modems-gpl3 "* ]]
[[ " $OPTIONAL_BUILD " == *" rustyrig-testdata "* ]]

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
[[ -z $(rrpk_optional_deb_build_modules "$tmp") ]]

# A license-only repo, or an incomplete package skeleton, remains optional.
mkdir -p "$tmp/rustyrig-modems-gpl3/debian" "$tmp/rustyrig-testdata/debian"
touch "$tmp/rustyrig-modems-gpl3/LICENSE"
touch "$tmp/rustyrig-modems-gpl3/Makefile"
[[ -z $(rrpk_optional_deb_build_modules "$tmp") ]]
touch "$tmp/rustyrig-modems-gpl3/debian/control"
[[ -z $(rrpk_optional_deb_build_modules "$tmp") ]]
touch "$tmp/rustyrig-modems-gpl3/debian/changelog"
[[ $(rrpk_optional_deb_build_modules "$tmp") == rustyrig-modems-gpl3 ]]

# The other repo becomes buildable independently.
touch "$tmp/rustyrig-testdata/Makefile" "$tmp/rustyrig-testdata/debian/control" "$tmp/rustyrig-testdata/debian/changelog"
mapfile -t ready < <(rrpk_optional_deb_build_modules "$tmp")
[[ ${#ready[@]} -eq 2 ]]
[[ "${ready[0]}" == rustyrig-modems-gpl3 ]]
[[ "${ready[1]}" == rustyrig-testdata ]]

grep -Fq 'for x in ${OPTIONAL_BUILD:-}; do' cleanup.sh
grep -Fq 'for x in ${OPTIONAL_BUILD:-}; do' build-nopkg.sh
grep -Fq 'SOURCES:-$BUILD' test-all.sh
echo "PASS: optional sources fetched, packaged, tested and cleaned independently"
