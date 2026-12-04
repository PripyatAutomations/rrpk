#!/usr/bin/env bash
# Portable package reinstall entry point. Debian retains its scoped,
# non-removing rebuild behavior and last-good backup.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
. "$root/packaging/manager.sh"
rrpk_package_dispatch reinstall "$@"
