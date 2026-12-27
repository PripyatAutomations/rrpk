#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
printf '%s\n' 'BUILD="first second"' 'OPTIONAL_BUILD="absent"' > "$work/.modules"
for r in first second; do
    mkdir -p "$work/src/$r"
    git -C "$work/src/$r" init -q
    printf 'int shared(void) { return 1; }\n' > "$work/src/$r/common.c"
    printf 'int different(void) { return %s; }\n' "$([[ $r == first ]] && echo 1 || echo 2)" > "$work/src/$r/different.c"
    git -C "$work/src/$r" add common.c different.c
    printf 'int untracked;\n' > "$work/src/$r/untracked.c"
done
perl scripts/audit-duplication.pl --root "$work" > "$work/report"
grep -Fq 'Exact duplicate groups: 1;' "$work/report"
grep -Fq 'first/common.c' "$work/report"
grep -Fq 'second/common.c' "$work/report"
grep -Fq 'different.c' "$work/report"
grep -Fq 'Missing checkouts (audit incomplete): absent' "$work/report"
! grep -Fq 'untracked.c' "$work/report"
if perl scripts/audit-duplication.pl --root "$work" --strict > /dev/null; then
    echo 'FAIL: strict audit accepted duplicates and missing sources' >&2
    exit 1
fi
echo 'PASS: tracked-source duplicate and divergence audit'
