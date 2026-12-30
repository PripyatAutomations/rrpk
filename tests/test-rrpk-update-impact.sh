#!/usr/bin/env bash
# Workflow-only changes must not interrupt the running toolkit or invalidate builds.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
. "$root/scripts/rrpk-update-impact.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
git config user.email rrpk-test@example.invalid
git config user.name "RRPK Tests"
mkdir -p .github/workflows packaging
printf 'build\n' > packaging/build.sh
printf 'ci-v1\n' > .github/workflows/windows.yml
git add .
git commit -qm initial
base=$(git rev-parse HEAD)
printf 'ci-v2\n' > .github/workflows/windows.yml
git add .
git commit -qm ci-only
ci=$(git rev-parse HEAD)
if rrpk_update_requires_restart "$base" "$ci"; then
    echo "FAIL: workflow-only update forced restart" >&2; exit 1
fi
if rrpk_update_requires_restart "$ci" "$ci"; then
    echo "FAIL: identical commits forced restart" >&2; exit 1
fi
# Documentation may change frequently while the backlog is maintained.
# Neither root-level notes nor nested docs should interrupt a running toolkit.
mkdir -p doc
printf 'milestone\n' > PROGRESS.md
printf 'user instructions\n' > README.txt
printf 'details\n' > doc/architecture.md
git add .
git commit -qm docs-only
docs=$(git rev-parse HEAD)
if rrpk_update_requires_restart "$ci" "$docs"; then
    echo "FAIL: documentation-only update forced restart" >&2; exit 1
fi
printf 'new-build\n' > packaging/build.sh
git add .
git commit -qm build-change
toolkit=$(git rev-parse HEAD)
if ! rrpk_update_requires_restart "$docs" "$toolkit"; then
    echo "FAIL: build-script update did not force restart" >&2; exit 1
fi
printf 'ci-v3\n' > .github/workflows/windows.yml
printf 'another-build\n' > packaging/build.sh
git add .
git commit -qm mixed-change
mixed=$(git rev-parse HEAD)
if ! rrpk_update_requires_restart "$toolkit" "$mixed"; then
    echo "FAIL: mixed CI and toolkit update did not force restart" >&2; exit 1
fi
printf 'other\n' > .github/dependabot.yml
git add .
git commit -qm non-workflow
other=$(git rev-parse HEAD)
if ! rrpk_update_requires_restart "$mixed" "$other"; then
    echo "FAIL: non-workflow .github changes did not force restart" >&2; exit 1
fi
echo "PASS: CI-only updates continue; executable/toolkit changes still restart"
