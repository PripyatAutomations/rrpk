#!/usr/bin/env bash
# Source updates are collection-aware and must never silently switch to main.
# One resolver handles dev, moving prereleases, tags and immutable snapshots.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
. .modules
. .package-scope.sh
. scripts/source-refs.sh
. scripts/rrpk-update-impact.sh
. scripts/rrpk-self-update.sh
. packaging/report.sh
rrpk_report_begin 'SOURCE UPDATE'
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

RRPK_REPORT_STAGE='updating rrpk'
rrpk_update_toolkit || exit $?

# rrpk_scope_parse always resolves a ref mode (explicit -c/-b/-t/default
# or the saved RRPK_CFG_COLLECTION). The old secondary branch/upstream loop
# was unreachable and made the intended source-selection behavior unclear.
RRPK_REPORT_STAGE='selecting source repositories'
rrpk_note step UPDATE "Selecting ${RRPK_REF_MODE} ${RRPK_REF_VALUE}"
rrpk_select_refs
