#!/usr/bin/env bash
# This target previously had no implementation. Fail clearly instead of
# silently reporting that packages were built.
set -euo pipefail
echo "Not implemented: build-win64-win1x_qemu.sh; select a supported build target" >&2
exit 1
