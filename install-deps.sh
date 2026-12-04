#!/usr/bin/env bash
# Portable entry point; distro-specific package operations live in packaging/.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
. "$root/packaging/manager.sh"
rrpk_package_dispatch install-deps "$@"
