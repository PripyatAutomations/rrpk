#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir -p src/sample
git -C src/sample init -q
git -C src/sample config user.email build-test@example.invalid
git -C src/sample config user.name "Build Test"
printf '%s\n' '1.2.3' > src/sample/.version
printf '%s\n' 'all:' '	@:' 'clean:' '	@echo clean >> ../clean.log' > src/sample/Makefile
printf '%s\n' first > src/sample/code.c
git -C src/sample add .
git -C src/sample commit -qm first
. "$root/packaging/rebuild-state.sh"
RRPK_REBUILD_DIR="$tmp/.rrpk-build-state"
rrpk_rebuild_prepare sample deb.client
[[ $(wc -l < src/clean.log) == 1 ]]
rrpk_rebuild_complete sample deb.client
rrpk_rebuild_prepare sample deb.client
[[ $(wc -l < src/clean.log) == 1 ]]
printf '%s\n' second >> src/sample/code.c
git -C src/sample add code.c
git -C src/sample commit -qm second
[[ $(cat src/sample/.version) == 1.2.3 ]]
rrpk_rebuild_prepare sample deb.client
[[ $(wc -l < src/clean.log) == 2 ]]
rrpk_rebuild_complete sample deb.client
rrpk_rebuild_prepare sample deb.client
[[ $(wc -l < src/clean.log) == 2 ]]
echo 'PASS: Git HEAD change with unchanged version forces one full clean'
