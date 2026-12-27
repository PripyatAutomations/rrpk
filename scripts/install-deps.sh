#!/usr/bin/env bash
# Private helper for ./toolkit install-deps; distro implementations live in packaging/.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
. "$root/packaging/manager.sh"
rrpk_package_dispatch install-deps "$@"
