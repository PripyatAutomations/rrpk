#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
. .package-scope.sh
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

# build-debs.sh already installs the just-built binaries with apt. Never
# uninstall the opposite side (or the shared SDK) during a scoped reinstall.
# Fetch build-system fixes before running distclean: otherwise a stale
# makefile can abort the reinstall before build-debs.sh gets to update.
./update-all.sh "$@"
./cleanup.sh "$@"
exec ./build-debs.sh "$@"
