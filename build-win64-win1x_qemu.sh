#!/usr/bin/env bash
# Compatibility wrapper: implementation moved into packaging/.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$root/packaging/build-win64-win1x_qemu.sh" "$@"
