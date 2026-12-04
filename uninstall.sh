#!/usr/bin/env bash
# Portable package removal entry point; never silently purge user state.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
. "$root/packaging/manager.sh"
rrpk_package_dispatch uninstall "$@"
