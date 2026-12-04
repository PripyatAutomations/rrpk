#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for script in packaging/build-debs.sh packaging/reinstall-deb.sh packaging/cleanup.sh packaging/uninstall-deb.sh tools/update-all.sh packaging/install-deps-deb.sh .package-scope.sh; do
    bash -n "$script"
done
. .package-scope.sh
rrpk_scope_parse
[[ "$RRPK_SCOPE" == all ]]
rrpk_scope_parse --all
[[ "$RRPK_SCOPE" == all ]]
rrpk_scope_parse --with-server
[[ "$RRPK_SCOPE" == server ]]
[[ "$(rrpk_scope_profile)" == pkg.rustyrig.server-only ]]
rrpk_scope_package rustyrig-server
! rrpk_scope_package rustyrig-client
! rrpk_scope_package rustyrig-client-gtk
! rrpk_scope_package gmatrix
rrpk_scope_package rustyrig-fwdsp
rrpk_scope_package rustyrig-common
rrpk_scope_parse --with-client
[[ "$RRPK_SCOPE" == client ]]
[[ "$(rrpk_scope_profile)" == pkg.rustyrig.client-only ]]
rrpk_scope_package rustyrig-client
rrpk_scope_package rustyrig-client-gtk
! rrpk_scope_package rustyrig-server
! rrpk_scope_package rustyrig-server-gpsd
! rrpk_scope_package rustyrig-server-hamlib
rrpk_scope_package rustyrig-modems
rrpk_scope_parse --with-client --with-server
[[ "$RRPK_SCOPE" == all ]]
rrpk_scope_parse --with-server --with-client
[[ "$RRPK_SCOPE" == all ]]
rrpk_scope_parse --all --with-server
[[ "$RRPK_SCOPE" == all ]]
if rrpk_scope_parse --nonesuch >/dev/null 2>&1; then
    echo "Unknown scope option accepted" >&2
    exit 1
fi
echo "PASS: Debian package scope flags, shared packages, and shell syntax"
