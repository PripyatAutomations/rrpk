#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for script in packaging/build-debs.sh packaging/reinstall-deb.sh packaging/cleanup.sh packaging/uninstall-deb.sh scripts/update-all.sh packaging/install-deps-deb.sh .package-scope.sh; do
    bash -n "$script"
done
. .package-scope.sh
rrpk_scope_parse
[[ "$RRPK_SCOPE" == all ]]
RRPK_ALLOW_LEGACY_SCOPE=1 rrpk_scope_parse --all
[[ "$RRPK_SCOPE" == all ]]
RRPK_ALLOW_LEGACY_SCOPE=1 rrpk_scope_parse --with-server
[[ "$RRPK_SCOPE" == server ]]
[[ "$(rrpk_scope_profile)" == pkg.rustyrig.server-only ]]
rrpk_scope_package rustyrig-server
! rrpk_scope_package rustyrig-client
! rrpk_scope_package rustyrig-client-gtk
! rrpk_scope_package gmatrix
rrpk_scope_package rustyrig-fwdsp
rrpk_scope_package rustyrig-common
RRPK_ALLOW_LEGACY_SCOPE=1 rrpk_scope_parse --with-client
[[ "$RRPK_SCOPE" == client ]]
[[ "$(rrpk_scope_profile)" == pkg.rustyrig.client-only ]]
rrpk_scope_package rustyrig-client
rrpk_scope_package rustyrig-client-gtk
! rrpk_scope_package rustyrig-server
! rrpk_scope_package rustyrig-server-gpsd
! rrpk_scope_package rustyrig-server-hamlib
rrpk_scope_package rustyrig-modems
RRPK_ALLOW_LEGACY_SCOPE=1 rrpk_scope_parse --with-client --with-server
[[ "$RRPK_SCOPE" == all ]]
RRPK_ALLOW_LEGACY_SCOPE=1 rrpk_scope_parse --with-server --with-client
[[ "$RRPK_SCOPE" == all ]]
RRPK_ALLOW_LEGACY_SCOPE=1 rrpk_scope_parse --all --with-server
[[ "$RRPK_SCOPE" == all ]]
if rrpk_scope_parse --nonesuch >/dev/null 2>&1; then
    echo "Unknown scope option accepted" >&2
    exit 1
fi
# Human-facing flags must fail with guidance to menuconfig.
for scope in --all --with-server --with-client; do
    if output=$(CI=false RRPK_ALLOW_LEGACY_SCOPE=0 bash -c '. ./.package-scope.sh; rrpk_scope_parse "$1"' _ "$scope" 2>&1); then
        echo "Legacy interactive scope incorrectly accepted: $scope" >&2
        exit 1
    fi
    [[ $output == *"./toolkit menuconfig"* ]] || {
        echo "Missing menuconfig guidance for $scope: $output" >&2
        exit 1
    }
done
echo "PASS: menuconfig-first scope selection, legacy CI compatibility and shell syntax"
# Verify load-limit parsing independently of the compiler-job budget.
rrpk_scope_parse -j8 -l -c dev
[[ $RRPK_BUILD_JOBS == 8 && $RRPK_BUILD_LOAD == unlimited && $RRPK_REF_VALUE == dev ]]
rrpk_scope_parse -l7.5
[[ $RRPK_BUILD_LOAD == 7.5 ]]
rrpk_scope_parse --max-load 4
[[ $RRPK_BUILD_LOAD == 4 ]]
rrpk_scope_parse --load-average=2.5
[[ $RRPK_BUILD_LOAD == 2.5 ]]
rrpk_scope_parse -l
MAKEFLAGS=-l1
rrpk_apply_load_limit
[[ $MAKEFLAGS == '-l1 -l' ]]
if rrpk_scope_parse -lbad >/dev/null 2>&1; then
    echo 'Invalid load limit was accepted' >&2
    exit 1
fi
echo 'PASS: GNU Make load-limit options'
