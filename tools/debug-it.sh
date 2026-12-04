#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
gdb -x src/rustyrig-fw/gdb/crashes.gdb "$(command -v rrclient)"
