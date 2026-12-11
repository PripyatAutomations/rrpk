#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for script in scripts/fetch-all.sh scripts/update-all.sh packaging/build-debs.sh packaging/build-nopkg.sh \
              packaging/cleanup.sh scripts/test-all.sh .modules .package-scope.sh; do
    bash -n "$script"
done
. .modules
. .package-scope.sh

[[ "$BUILD" == "librustyaxe librrprotocol callsign-lookup librustyrig rustyrig-rrserver rustyrig-client rustyrig-rrbridge rustyrig-modems" ]]
[[ " $SOURCES " != *" rustyrig-fw "* ]]
[[ " $SOURCES " == *" rustyrig-modems-gpl3 "* ]]
[[ " $SOURCES " != *" rustyrig-testdata "* ]]
[[ " $OPTIONAL_BUILD " == *" rustyrig-modems-gpl3 "* ]]
[[ " $OPTIONAL_BUILD " != *" rustyrig-testdata "* ]]
[[ "$TESTDATA_BUILD" == rustyrig-testdata ]]

rrpk_scope_parse --all
[[ "$RRPK_WITH_TESTDATA" == 0 ]]
[[ $(rrpk_selected_sources) != *rustyrig-testdata* ]]
[[ $(rrpk_optional_source_modules) != *rustyrig-testdata* ]]
rrpk_scope_parse --with-client --with-testdata -j2
[[ "$RRPK_WITH_TESTDATA" == 1 ]]
[[ "$RRPK_SCOPE" == client ]]
[[ "$RRPK_BUILD_JOBS" == 2 ]]
[[ $(rrpk_selected_sources) == *rustyrig-testdata* ]]
[[ $(rrpk_optional_source_modules) == *rustyrig-testdata* ]]

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
[[ -z $(rrpk_optional_deb_build_modules "$tmp") ]]

# An incomplete optional project cannot be built even with opt-in.
mkdir -p "$tmp/rustyrig-modems-gpl3/debian" "$tmp/rustyrig-testdata/debian"
touch "$tmp/rustyrig-modems-gpl3/LICENSE" "$tmp/rustyrig-modems-gpl3/Makefile"
[[ -z $(rrpk_optional_deb_build_modules "$tmp") ]]
touch "$tmp/rustyrig-modems-gpl3/debian/control"
[[ -z $(rrpk_optional_deb_build_modules "$tmp") ]]
touch "$tmp/rustyrig-modems-gpl3/debian/changelog"
[[ $(rrpk_optional_deb_build_modules "$tmp") == rustyrig-modems-gpl3 ]]

# Fixture package exists but is excluded from ordinary Debian builds.
touch "$tmp/rustyrig-testdata/Makefile" "$tmp/rustyrig-testdata/debian/control" \
      "$tmp/rustyrig-testdata/debian/changelog"
rrpk_scope_parse --all
[[ $(rrpk_optional_deb_build_modules "$tmp") == rustyrig-modems-gpl3 ]]
rrpk_scope_parse --with-testdata
mapfile -t ready < <(rrpk_optional_deb_build_modules "$tmp")
[[ ${#ready[@]} -eq 2 ]]
[[ "${ready[0]}" == rustyrig-modems-gpl3 ]]
[[ "${ready[1]}" == rustyrig-testdata ]]

grep -Fq 'rrpk_optional_source_modules' packaging/cleanup.sh
grep -Fq 'rrpk_optional_source_modules' packaging/build-nopkg.sh
grep -Fq 'rrpk_selected_sources' scripts/fetch-all.sh
grep -Fq 'rrpk_selected_sources' scripts/update-all.sh
grep -Fq 'rrpk_selected_sources' scripts/test-all.sh
grep -Fq 'rrpk_optional_deb_build_modules' packaging/build-debs.sh
echo "PASS: production excludes testdata fetch/build/install; --with-testdata opts in"
