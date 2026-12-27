#!/usr/bin/env bash
# Install only package artifacts built by rrpk (never dnf install from random URLs).
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
command -v dnf >/dev/null || { echo 'DNF is required on RPM hosts' >&2; exit 2; }
scope=all
for a in "$@"; do
  case "$a" in --with-client) scope=client;; --with-server) scope=server;; --all) scope=all;; *) echo "Unknown option: $a" >&2; exit 2;; esac
done
shopt -s nullglob
rpms=(dist/rpm/*.rpm)
(("${#rpms[@]}")) || { echo 'No built RPM files. Run ./toolkit build first.' >&2; exit 1; }
selected=()
for rpm in "${rpms[@]}"; do
  name=$(rpm -qp --qf '%{NAME}' "$rpm")
  case "$scope:$name" in
    client:rustyrig-server*|server:rustyrig-client*) continue;;
  esac
  selected+=("$rpm")
done
(("${#selected[@]}")) || { echo 'No RPMs matched the selected scope.' >&2; exit 1; }
if ((EUID == 0)); then dnf install -y -- "${selected[@]}"
else sudo dnf install -y -- "${selected[@]}"; fi
