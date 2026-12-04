#!/usr/bin/env bash
# Compatibility entry point for packaging/cleanup.sh.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$root/packaging/cleanup.sh" "$@"
