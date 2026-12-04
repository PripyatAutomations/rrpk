#!/usr/bin/env bash
# Compatibility entry point for packaging/install-deb-test-deps.sh.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$root/packaging/install-deb-test-deps.sh" "$@"
