#!/usr/bin/env bash
# Offline regression: menuconfig may retire optional package families,
# but must never authorize removal of core or opposite-scope packages.
set -euo pipefail
cd "$(dirname "$0")/.."
. packaging/optional-removals.sh
RRPK_CFG_SERVER_GPIO=0
RRPK_CFG_SERVER_GPSD=1
RRPK_CFG_SERVER_HAMLIB=1
plan=$'Inst rustyrig-server [1] (2 local)\nRemv rustyrig-server-gpiod-dbgsym [1]\nRemv rustyrig-server-gpiod [1]\nConf rustyrig-server (2 local)'
declare -a removed=()
rrpk_optional_removal_plan rustyrig-rrserver "$plan" removed
[[ ${#removed[@]} == 2 ]]
[[ ${removed[0]} == rustyrig-server-gpiod-dbgsym ]]
[[ ${removed[1]} == rustyrig-server-gpiod ]]
if rrpk_optional_removal_plan rustyrig-client "$plan" removed 2>/dev/null; then
    echo 'Client must not retire server packages' >&2; exit 1
fi
if rrpk_optional_removal_plan rustyrig-rrserver \
    $'Remv rustyrig-server-gpiod [1]\nRemv rustyrig-server [1]' removed 2>/dev/null; then
    echo 'Core removal must never be approved' >&2; exit 1
fi
if rrpk_optional_removal_plan rustyrig-rrserver \
    $'Remv rustyrig-server-gpiod [1]\nRemv rustyrig-client [1]' removed 2>/dev/null; then
    echo 'Opposite scope removal must never be approved' >&2; exit 1
fi
if rrpk_optional_removal_plan rustyrig-rrserver \
    'Remv rustyrig-server-gpsd [1]' removed 2>/dev/null; then
    echo 'Enabled optional provider must not be retired' >&2; exit 1
fi
RRPK_CFG_SERVER_GPIO=1
if rrpk_optional_removal_plan rustyrig-rrserver "$plan" removed 2>/dev/null; then
    echo 'Enabled GPIO provider must not be removed' >&2; exit 1
fi
RRPK_CFG_SERVER_GPIO=0
RRPK_CFG_SERVER_HTTP=0
rrpk_optional_removal_allowed rustyrig-rrserver rustyrig-server-directory-http
rrpk_optional_removal_allowed rustyrig-rrserver rustyrig-server-mesh-enroll-dbgsym
RRPK_CFG_SERVER_HTTP=1
if rrpk_optional_removal_allowed rustyrig-rrserver rustyrig-server-directory-http; then
    echo 'Enabled HTTP helper must not be retired' >&2; exit 1
fi
RRPK_CFG_HTTP_CURL=0
rrpk_optional_removal_allowed librustyaxe librustyaxe-http-curl
rrpk_optional_removal_allowed librustyaxe librustyaxe-http-curl-dbgsym
RRPK_CFG_HTTP_CURL=1
if rrpk_optional_removal_allowed librustyaxe librustyaxe-http-curl; then
    echo 'Enabled HTTP backend must not be retired' >&2; exit 1
fi
if rrpk_optional_removal_allowed librustyaxe librustyaxe1; then
    echo 'Core RustyAxe must not be retired' >&2; exit 1
fi
RRPK_CONFIRM_OPTIONAL_REMOVALS=1 rrpk_optional_removal_confirm rustyrig-rrserver \
    rustyrig-server-gpiod rustyrig-server-gpiod-dbgsym >/dev/null
echo 'PASS: menuconfig optional removal whitelist and approval'
