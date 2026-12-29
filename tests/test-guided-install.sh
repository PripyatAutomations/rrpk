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
grep -Fq 'dpkg-query -W' packaging/first-run.sh
grep -Fq "ask 'Install the amateur-radio prefix database (hamradio-files)?' Y" packaging/first-run.sh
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
echo 'PASS: guided install entrypoint and safety checks'
