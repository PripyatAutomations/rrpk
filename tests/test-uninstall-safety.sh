#!/usr/bin/env bash
# Exercise the real uninstall entry point without touching any system packages.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/packaging" "$work/bin" "$work/src"
cp "$root/packaging/uninstall-deb.sh" "$work/packaging/"
cat > "$work/.package-scope.sh" <<'MOCK'
rrpk_scope_parse() { RRPK_SCOPE=client; }
MOCK
cat > "$work/packaging/report.sh" <<'MOCK'
rrpk_report_begin() { :; }
rrpk_banner() { printf '%s\n' "$*"; }
MOCK
cat > "$work/bin/dpkg-query" <<'MOCK'
#!/bin/bash
state=installed
if [[ -e "$RRPK_TEST_STATE" ]]; then
    state=$(cat "$RRPK_TEST_STATE")
fi
if [[ $* == *'binary:Package'* ]]; then
    printf 'rustyrig-client\t%s\nlibnotify4\tinstalled\n' "$state"
else
    printf '%s' "$state"
fi
MOCK
cat > "$work/bin/apt-get" <<'MOCK'
#!/bin/bash
printf '%s\n' "$*" >> "$RRPK_TEST_LOG"
if [[ $1 == --simulate ]]; then
    [[ ${RRPK_FAIL_SIMULATION:-0} != 1 ]] || exit 100
    if [[ $2 == purge ]]; then
        echo 'Purg rustyrig-client [1.2.0]'
    else
        echo 'Remv rustyrig-client [1.2.0]'
    fi
    if [[ ${RRPK_EXTRA_REMOVAL:-0} == 1 ]]; then
        echo 'Remv libnotify4 [1.0]'
    fi
else
    case $1 in
        remove) echo config-files > "$RRPK_TEST_STATE" ;;
        purge) echo not-installed > "$RRPK_TEST_STATE" ;;
        *) exit 98 ;;
    esac
fi
MOCK
cat > "$work/bin/sudo" <<'MOCK'
#!/bin/bash
[[ ${1:-} != -n ]] || shift
exec "$@"
MOCK
cat > "$work/bin/debconf-show" <<'MOCK'
#!/bin/bash
exit 0
MOCK
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH" RRPK_TEST_LOG="$work/apt.log" RRPK_TEST_STATE="$work/state"
run() {
    # No controlling TTY: do not attempt the optional second purge prompt.
    setsid bash "$work/packaging/uninstall-deb.sh" > "$work/output" 2>&1
}
reset() {
    rm -f "$RRPK_TEST_STATE"
    : > "$RRPK_TEST_LOG"
    unset RRPK_EXTRA_REMOVAL RRPK_FAIL_SIMULATION RRPK_PURGE
}
reset
export RRPK_EXTRA_REMOVAL=1
if run; then
    echo 'Unsafe transitive uninstall accepted' >&2; exit 1
fi
grep -Fq libnotify4 "$work/output"
[[ $(wc -l < "$RRPK_TEST_LOG") == 1 ]]
grep -Fq -- '--simulate remove' "$RRPK_TEST_LOG"
[[ ! -e "$RRPK_TEST_STATE" ]]
reset
export RRPK_FAIL_SIMULATION=1
if run; then
    echo 'Uninstall proceeded without a valid simulation' >&2; exit 1
fi
[[ $(wc -l < "$RRPK_TEST_LOG") == 1 ]]
[[ ! -e "$RRPK_TEST_STATE" ]]
reset
run
grep -Fxq 'remove -- rustyrig-client' "$RRPK_TEST_LOG"
! grep -Eq '^(purge|autoremove)' "$RRPK_TEST_LOG"
[[ $(cat "$RRPK_TEST_STATE") == config-files ]]
reset
export RRPK_PURGE=1
run
grep -Fxq 'purge -- rustyrig-client' "$RRPK_TEST_LOG"
[[ $(cat "$RRPK_TEST_STATE") == not-installed ]]
echo 'PASS: simulated uninstall rejects unrelated removals and preserves configuration by default'
