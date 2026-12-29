#!/usr/bin/env bash
# Guard the documented first-run flow without network, sudo or a build.
set -euo pipefail
cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
for script in toolkit packaging/first-run.sh packaging/menuconfig.sh \
    packaging/menuconfig-setup.sh; do
    bash -n "$script"
done
grep -Fq 'exec bash "$root/packaging/first-run.sh" "$@"' toolkit
grep -Fq 'RRPK_MENUCONFIG_SKIP_SETUP=1 bash packaging/menuconfig.sh' packaging/first-run.sh
grep -Fq 'bash scripts/update-all.sh --collection "$collection"' packaging/first-run.sh
grep -Fq 'export RRPK_SOURCES_UPDATED=1' packaging/first-run.sh
grep -Fq 'exit 75' packaging/first-run.sh
! grep -Fq 'bash scripts/fetch-all.sh --collection "$collection"' packaging/first-run.sh
grep -Fq 'bash packaging/install-deps-deb.sh --list-missing' packaging/first-run.sh
grep -Fq 'bash packaging/optional-packages.sh --list-missing' packaging/first-run.sh
grep -Fq 'bash packaging/optional-packages.sh --install' packaging/first-run.sh
grep -Fq "ask 'Build and install the selected RustyRig components now?' Y" packaging/first-run.sh
grep -Fq "prompt='[Y/n]'" packaging/first-run.sh
grep -Fq "'') [[ \$default == Y ]]" packaging/first-run.sh
grep -Fq 'exec bash toolkit build "$@"' packaging/first-run.sh
grep -Fq './toolkit install' README.txt
grep -Fq './toolkit install' README.md
! grep -Fq 'Build when ready: ./toolkit build -j4' packaging/menuconfig-setup.sh
# CI must not enter the interactive wizard, or trigger fetch/install activity.
log=$(mktemp)
trap 'rm -f "$log"' EXIT
if CI=true bash toolkit install >"$log" 2>&1; then
    echo 'CI unexpectedly entered the interactive install flow' >&2
    exit 1
fi
grep -Fq 'guided install is for users' "$log"
# A non-master toolkit must stop even before asking to configure anything.
tmp=$(mktemp -d)
trap 'rm -f "$log"; rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin"
cat > "$tmp/bin/git" <<'MOCK'
#!/bin/bash
[[ "$*" == 'branch --show-current' ]] || exit 99
printf '%s\n' "${RRPK_TEST_BRANCH:-v1.2.1-pre}"
MOCK
chmod +x "$tmp/bin/git"
set +e
PATH="$tmp/bin:$PATH" CI=false RRPK_CI_EPHEMERAL=0 \
    bash toolkit install >"$log" 2>&1
status=$?
set -e
[[ $status == 2 ]]
grep -Fq 'rrpk toolkit must be on master' "$log"
grep -Fq 'choose v1.2.1-pre in menuconfig' "$log"
! grep -Fq 'Review build dependencies' "$log"
! grep -Fq 'Configure components' "$log"
echo 'PASS: guided install entrypoint and safety checks'
