#!/usr/bin/env bash
# Guided, opt-in first run. No root work or build starts without consent.
set -euo pipefail
cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
. packaging/manager.sh
. packaging/build-config.sh

ask() {
    local question=$1 default=${2:-N} answer prompt
    prompt='[y/N]'
    [[ $default == Y ]] && prompt='[Y/n]'
    if ! (: </dev/tty >/dev/tty) 2>/dev/null; then
        echo "Interactive installation requires a terminal (/dev/tty)." >&2
        return 2
    fi
    printf '%s %s ' "$question" "$prompt" >/dev/tty
    IFS= read -r answer </dev/tty || return 2
    case "${answer,,}" in
        y|yes) return 0 ;;
        '') [[ $default == Y ]] ;;
        *) return 1 ;;
    esac
}
step() { printf '\n==> %s\n' "$1"; }
fail() { echo "Installation stopped: $*" >&2; exit 2; }
[[ ${CI:-} != true && ${RRPK_CI_EPHEMERAL:-0} != 1 ]] ||
    fail "Use the noninteractive build command in CI; guided install is for users."
# The toolkit itself is maintained on master. Source collections can
# follow prerelease branches independently. Reject the wrong toolkit
# checkout before configuration, source changes, or package approval.
branch=$(git branch --show-current) ||
    fail "Could not determine the rrpk toolkit branch. Run this command in a Git checkout."
if [[ $branch != master ]]; then
    fail "rrpk toolkit must be on master (currently: ${branch:-detached HEAD}). Run git switch master, then ./toolkit install and choose v1.2.1-pre in menuconfig for prerelease builds."
fi
# Build-specific source overrides would make the wizard fetch/dependency-check
# a different set from the one ultimately built. Source collection is chosen
# in menuconfig; only build concurrency may be overridden here.
for option in "$@"; do
    case "$option" in
        -j[1-9]*|-l|-l[0-9]*)
            ;;
        *)
            fail "Unsupported install argument: $option. Select sources in menuconfig; use ./toolkit build for advanced flags." ;;
    esac
done
(: </dev/tty >/dev/tty) 2>/dev/null ||
    fail "Run ./toolkit install from a terminal. Use ./toolkit build for automation."

case "$(rrpk_package_family)" in
    deb|brew|rpm) ;;
    *) fail "This platform has no supported guided package installation." ;;
esac

# Refresh rrpk *before* asking whether to reconfigure. A changed toolkit
# must restart before its old wizard can display or save new configuration.
# This does not switch source collections or touch source repositories.
step '0/4  Check for rrpk toolkit updates'
. scripts/rrpk-update-impact.sh
. scripts/rrpk-self-update.sh
if rrpk_update_toolkit; then
    :
else
    status=$?
    if (( status == 75 )); then
        echo 'rrpk toolkit changed. Rerun ./toolkit install before configuration.' >&2
        exit 75
    fi
    fail "Unable to update rrpk toolkit."
fi

printf 'RustyRig setup\n==============\n'
echo 'This wizard configures a build, updates sources, previews dependencies,'
echo 'and asks before any package changes or RustyRig installation.'
config=${RRPK_CONFIG_FILE:-"$PWD/.rrpk-build.conf"}
configure_interactively() {
    local frontend=packaging/menuconfig.sh
    if ! command -v whiptail >/dev/null 2>&1 ||
       [[ -z ${TERM:-} || ${TERM:-dumb} == dumb ]] ||
       { command -v tput >/dev/null 2>&1 &&
         { [[ $(tput lines 2>/dev/null || echo 0) -lt 20 ]] ||
           [[ $(tput cols 2>/dev/null || echo 0) -lt 70 ]]; }; }; then
        frontend=packaging/config-prompts.sh
        echo 'Using plain-text configuration (whiptail/terminal UI unavailable).'
    fi
    RRPK_MENUCONFIG_SKIP_SETUP=1 bash "$frontend"
}
if [[ ! -r $config ]]; then
    step '1/4  Configure components and source collection'
    configure_interactively ||
        fail "Configuration was cancelled. Run ./toolkit install to resume."
    [[ -r $config ]] || fail "No build configuration was saved."
else
    step '1/4  Existing configuration'
    echo "Using $config"
    if ask 'Change configuration?'; then
        configure_interactively ||
            fail "Configuration was cancelled."
    fi
fi
rrpk_config_load
rrpk_config_require_buildable || fail "The saved feature plan cannot yet be built. Run ./toolkit menuconfig."
collection=${RRPK_CFG_COLLECTION:-dev}
step '2/4  Update selected source repositories'
echo "Selected collection: $collection"
# This is the wizard's single source refresh. Unlike fetch-all, update-all
# fast-forwards existing checkouts as well as cloning missing repositories.
# It also updates rrpk/master first and exits 75 if toolkit scripts changed:
# NEVER continue an installation with code from two toolkit revisions.
if bash scripts/update-all.sh --collection "$collection"; then
    :
else
    status=$?
    if (( status == 75 )); then
        echo 'rrpk was updated. Re-run ./toolkit install with the new toolkit.' >&2
        exit 75
    fi
    fail "Source update failed. Inspect sources with ./toolkit collection status."
fi
# menuconfig was already run with SKIP_SETUP, and the Debian builder would
# otherwise update once more. Only this guided invocation owns the skip.
export RRPK_SOURCES_UPDATED=1
step 'Selected build plan'
bash toolkit plan || fail "Could not resolve the selected build plan."

step '3/4  Review build dependencies'
family=$(rrpk_package_family)
case "$family" in
    deb)
        # dpkg-dev is needed for the full Debian control-file dependency plan.
        if ! perl -MDpkg::Control -MDpkg::Deps -MDpkg::Arch -e 1 >/dev/null 2>&1; then
            echo 'Debian package metadata parser (dpkg-dev) is missing.'
            if ! ask 'Install dpkg-dev using APT?'; then
                fail "Install dpkg-dev and rerun ./toolkit install."
            fi
            if (( EUID == 0 )); then
                apt-get install -y --no-remove --no-install-recommends dpkg-dev ||
                    fail "Could not install dpkg-dev."
            else
                command -v sudo >/dev/null || fail "sudo is required to install dpkg-dev."
                sudo apt-get install -y --no-remove --no-install-recommends dpkg-dev ||
                    fail "Could not install dpkg-dev."
            fi
        fi
        plan=$(mktemp "${TMPDIR:-/tmp}/rrpk-first-run.XXXXXXXX") || exit 1
        trap 'rm -f -- "$plan"' EXIT
        bash packaging/install-deps-deb.sh --list-missing >"$plan" ||
            fail "Could not resolve dependencies. Review APT sources and ./toolkit deps-list."
        if [[ -s $plan ]]; then
            echo 'APT proposes installing/upgrading these packages:'
            sed 's/^/  /' "$plan"
            if ! ask 'Install the listed build dependencies?'; then
                fail "Dependency installation declined. No build started."
            fi
            if (( EUID == 0 )); then
                bash toolkit install-deps || fail "Dependency installation failed."
            else
                command -v sudo >/dev/null || fail "sudo is required for build dependencies."
                sudo env RRPK_CONFIG_FILE="$config" bash toolkit install-deps ||
                    fail "Dependency installation failed."
            fi
        else
            echo 'All selected build dependencies are present.'
        fi
        # Optional packages are chosen in menuconfig and handled by their
        # own opt-in installer; never silently install all APT Recommends.
        echo 'Checking separately selected optional Recommends/Suggests...'
        bash packaging/optional-packages.sh --list-missing ||
            fail "Could not resolve the selected optional packages."
        bash packaging/optional-packages.sh --install ||
            fail "Optional package review failed."
        ;;
    brew)
        plan=$(mktemp "${TMPDIR:-/tmp}/rrpk-first-run.XXXXXXXX") || exit 1
        trap 'rm -f -- "$plan"' EXIT
        bash packaging/install-deps-brew.sh --list-missing >"$plan" ||
            fail "Could not check Homebrew dependencies."
        if [[ -s $plan ]]; then
            echo 'Missing Homebrew dependencies:'
            sed 's/^/  /' "$plan"
            ask 'Install these Homebrew dependencies?' ||
                fail "Dependency installation declined. No build started."
            bash toolkit install-deps || fail "Dependency installation failed."
        else
            echo 'All selected Homebrew dependencies are present.'
        fi
        ;;
    rpm)
        echo 'RPM dependency installer will calculate the selected package requirements.'
        ask 'Install the required RPM build dependencies?' ||
            fail "Dependency installation declined. No build started."
        if (( EUID == 0 )); then
            bash toolkit install-deps || fail "Dependency installation failed."
        else
            command -v sudo >/dev/null || fail "sudo is required for build dependencies."
            sudo env RRPK_CONFIG_FILE="$config" bash toolkit install-deps ||
                fail "Dependency installation failed."
        fi
        ;;
esac

step '4/4  Build and install RustyRig'
echo 'The build/install stage may configure packages and services.'
echo 'For a first-time server, debconf must collect station identity before'
echo 'the service can start; the existing package safety gates remain active.'
echo 'No RustyRig packages have been installed by this wizard yet.'
if ! ask 'Build and install the selected RustyRig components now?' Y; then
    echo 'No build started. Resume with ./toolkit install.'
    exit 0
fi
# Keep build processes unprivileged; the existing platform builder performs
# narrowly-scoped package actions and the server debconf identity gate.
exec bash toolkit build "$@"
