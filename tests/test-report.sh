#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
. packaging/report.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export TERM=xterm
export NO_COLOR=1
rrpk_banner success 'SUCCESS' 'Packages built: 2' > "$work/out"
grep -q SUCCESS "$work/out"
grep -q 'Packages built: 2' "$work/out"
rrpk_banner restart 'RESTART REQUIRED' 'Run again' 2>"$work/err"
grep -q 'RESTART REQUIRED' "$work/err"
status=0
bash -c 'set -eu; . packaging/report.sh; rrpk_report_begin TEST; RRPK_REPORT_STAGE=compile; exit 42' 2>"$work/fail" || status=$?
[[ $status == 42 ]]
grep -q 'TEST STOPPED' "$work/fail"
grep -q 'Stage: compile' "$work/fail"
grep -q 'Exit status: 42' "$work/fail"
status=0
bash -c 'set -eu; . packaging/report.sh; rrpk_report_begin TEST; exit 75' 2>"$work/restart" || status=$?
[[ $status == 75 && ! -s $work/restart ]]
bash -c 'set -eu; . packaging/report.sh; rrpk_report_begin TEST; exit 0' 2>"$work/success"
[[ ! -s $work/success ]]
if grep -q "$(printf '\033')" "$work/out" "$work/err" "$work/fail"; then
    echo 'FAIL: ANSI escapes in redirected output' >&2
    exit 1
fi
mkdir -p "$work/pkg/DEBIAN"
printf 'Package: rrpk-test-dev\nVersion: 1.0\nArchitecture: all\nMaintainer: rrpk <test@example.invalid>\nDescription: test fixture\nSection: libdevel\n' > "$work/pkg/DEBIAN/control"
dpkg-deb --build "$work/pkg" "$work/test.deb" >/dev/null
rrpk_package_summary "$work/test.deb" > "$work/summary"
grep -q 'development.*rrpk-test-dev.*all.*1.0' "$work/summary"
echo 'PASS: terminal reporting, exit status and package metadata'
