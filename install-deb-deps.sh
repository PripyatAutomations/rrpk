#!/bin/bash
# Compatibility entry point; keep one implementation for both spellings.
set -euo pipefail
cd "$(dirname "$0")"
exec ./install-deb-dep.sh "$@"
