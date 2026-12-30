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
# A normal source-only commit must preserve compiled objects and not clean.
[[ $(wc -l < src/clean.log) == 1 ]]
rrpk_rebuild_complete sample deb.client
rrpk_rebuild_prepare sample deb.client
[[ $(wc -l < src/clean.log) == 1 ]]
# A header change invalidates dependent translation units and forces cleanup.
printf '%s\n' '#define BUILD_ABI 2' > src/sample/abi.h
git -C src/sample add abi.h
git -C src/sample commit -qm header
rrpk_rebuild_prepare sample deb.client
[[ $(wc -l < src/clean.log) == 2 ]]
rrpk_rebuild_complete sample deb.client
# Explicit rebuild requests and version changes still perform full clean.
rrpk_rebuild_mark_pending sample
rrpk_rebuild_prepare sample deb.client
[[ $(wc -l < src/clean.log) == 3 ]]
rrpk_rebuild_complete sample deb.client
printf '%s\n' 1.2.4 > src/sample/.version
git -C src/sample add .version
git -C src/sample commit -qm release
rrpk_rebuild_prepare sample deb.client
[[ $(wc -l < src/clean.log) == 4 ]]
echo 'PASS: incremental source commits, header changes, explicit clean and new version'
