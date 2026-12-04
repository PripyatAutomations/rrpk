#!/usr/bin/env bash
# Compatibility entry point. Keep older rrpk workflows functional.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$root/packaging/install-deps-arch.sh" "$@"
