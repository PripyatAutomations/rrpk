#!/usr/bin/env bash
# Run the wizard in a disposable terminal with mock source/package backends.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/packaging" "$work/scripts" "$work/bin"
cp "$root/packaging/first-run.sh" "$work/packaging/"
touch "$work/.rrpk-build.conf"
cat > "$work/packaging/manager.sh" <<'MOCK'
rrpk_package_family() { echo deb; }
MOCK
cat > "$work/packaging/build-config.sh" <<'MOCK'
rrpk_config_load() { RRPK_CFG_COLLECTION=v1.2.1-pre; }
rrpk_config_require_buildable() { :; }
MOCK
cat > "$work/scripts/update-all.sh" <<'MOCK'
#!/bin/bash
echo "update $*" >> "$RRPK_TEST_LOG"
exit "${RRPK_UPDATE_STATUS:-0}"
MOCK
cat > "$work/packaging/install-deps-deb.sh" <<'MOCK'
#!/bin/bash
[[ $* == --list-missing ]] || exit 99
echo 'build-sdk'
echo preview >> "$RRPK_TEST_LOG"
MOCK
cat > "$work/packaging/optional-packages.sh" <<'MOCK'
#!/bin/bash
echo "optional $*" >> "$RRPK_TEST_LOG"
MOCK
cat > "$work/toolkit" <<'MOCK'
#!/bin/bash
echo "toolkit $*" >> "$RRPK_TEST_LOG"
case $1 in
    plan|install-deps) ;;
    build) [[ ${RRPK_SOURCES_UPDATED:-0} == 1 && $* == 'build -j8' ]] ;;
    *) exit 99 ;;
esac
MOCK
cat > "$work/bin/git" <<'MOCK'
#!/bin/bash
[[ $* == 'branch --show-current' ]] || exit 99
echo master
MOCK
cat > "$work/bin/perl" <<'MOCK'
#!/bin/bash
exit 0
MOCK
cat > "$work/bin/sudo" <<'MOCK'
#!/bin/bash
exec "$@"
MOCK
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH" RRPK_TEST_LOG="$work/trace"
export CI=false RRPK_CI_EPHEMERAL=0 RRPK_CONFIG_FILE="$work/.rrpk-build.conf"
cd "$work"
run() {
    printf '%s' "$1" | script -qec 'bash packaging/first-run.sh -j8' /dev/null > "$work/output" 2>&1
}
: > "$RRPK_TEST_LOG"
export RRPK_UPDATE_STATUS=75
set +e
run $'n\n'
status=$?
set -e
[[ $status == 75 ]]
grep -Fq 'Re-run ./toolkit install' "$work/output"
[[ $(cat "$RRPK_TEST_LOG") == 'update --collection v1.2.1-pre' ]]
unset RRPK_UPDATE_STATUS
: > "$RRPK_TEST_LOG"
set +e
run $'n\nn\n'
status=$?
set -e
[[ $status == 2 ]]
grep -Fq 'Dependency installation declined' "$work/output"
! grep -q 'toolkit install-deps\|toolkit build' "$RRPK_TEST_LOG"
: > "$RRPK_TEST_LOG"
run $'n\ny\ny\n'
grep -Fxq 'toolkit install-deps' "$RRPK_TEST_LOG"
grep -Fxq 'optional --list-missing' "$RRPK_TEST_LOG"
grep -Fxq 'optional --install' "$RRPK_TEST_LOG"
grep -Fxq 'toolkit build -j8' "$RRPK_TEST_LOG"
[[ $(grep -c '^update ' "$RRPK_TEST_LOG") == 1 ]]
echo 'PASS: guided update restart, dependency decline and single refresh before build'
