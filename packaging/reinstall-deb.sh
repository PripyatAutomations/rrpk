#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
. .package-scope.sh
. .last-good.sh
. packaging/report.sh
rrpk_report_begin 'REINSTALL'
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

# Capture the previous fully installed package set BEFORE cleanup removes
# deb/*.deb. A regression or failed build must not replace last-good/.
RRPK_REPORT_STAGE="updating sources"
./scripts/update-all.sh "$@"
export RRPK_SOURCES_UPDATED=1
rrpk_last_good_backup "$PWD"

# build-debs.sh already installs the just-built binaries with apt. Never
# uninstall the opposite side (or the shared SDK) during a scoped reinstall.
# Fetch build-system fixes before running distclean: otherwise a stale
# makefile can abort the reinstall before build-debs.sh gets to update.
# Incremental builds reuse verified, unchanged SDK packages. Do not run
# distclean here: it defeats caching and needlessly rebuilds every library.
exec ./packaging/build-debs.sh "$@"
