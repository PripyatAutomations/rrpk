#!/usr/bin/env bash
# DNF upgrades/reinstalls local rpms, keeping the package database authoritative.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
shopt -s nullglob
rpms=(dist/rpm/*.rpm)
(("${#rpms[@]}")) || { echo 'No RPMs present: run ./toolkit build.' >&2; exit 1; }
exec bash packaging/install-rpm.sh "$@"
