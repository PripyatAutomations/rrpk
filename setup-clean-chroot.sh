#!/usr/bin/env bash
# Compatibility entry point for packaging/setup-clean-chroot.sh.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$root/packaging/setup-clean-chroot.sh" "$@"
