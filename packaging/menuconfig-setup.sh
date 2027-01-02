#!/usr/bin/env bash
# Guide menuconfig through missing source checkouts and build-only SDK setup.
# No APT/root operation happens without an explicit user confirmation.
set -euo pipefail
cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
. .modules
. packaging/build-config.sh
. packaging/manager.sh
rrpk_config_load

setup_question() {
    local prompt=$1 default=${2:-no} answer='' suffix=' [y/N] '
    [[ $default != yes ]] || suffix=' [Y/n] '
    # A caller can redirect stdio for logging while still having a real
    # controlling terminal. Show the prompt and read from that terminal.
    if (: </dev/tty >/dev/tty) 2>/dev/null; then
        printf '%s%s' "$prompt" "$suffix" >/dev/tty
        read -r answer </dev/tty || return 1
    else
        printf '%s%s' "$prompt" "$suffix" >&2
        read -r answer || return 1
    fi
    case "$answer" in
        y|Y|yes|YES) return 0 ;;
        '') [[ $default == yes ]] ;;
        *) return 1 ;;
    esac
}
setup_missing_sources() {
    local module
    while IFS= read -r module; do
        [[ -n $module ]] || continue
        if [[ ! -d src/$module/.git && ! -f src/$module/.git ]]; then
            printf '%s\n' "$module"
        fi
    done < <(rrpk_config_modules; rrpk_config_optional_modules)
}
setup_sources() {
    local missing
    missing=$(setup_missing_sources)
    [[ -n $missing ]] || return 0
    printf '\nMissing RustyRig source checkouts for this selection:\n' >&2
    printf '  %s\n' $missing >&2
    if ! setup_question "Fetch missing sources now? Existing trees will not be updated." yes; then
        echo "Fetching skipped. You can still change menu settings offline." >&2
        return 1
    fi
    echo "Fetching only missing source checkouts..." >&2
    if ! bash scripts/fetch-all.sh; then
        echo "Fetch failed. Check connectivity, then use ./toolkit fetch." >&2
        return 1
    fi
    missing=$(setup_missing_sources)
    if [[ -n $missing ]]; then
        printf 'Some selected sources are still missing:\n  %s\n' $missing >&2
        return 1
    fi
    echo "Selected source checkouts are ready." >&2
}
setup_summary() {
    echo
    echo 'RustyRig build selection saved'
    echo '-------------------------------'
    echo '  Core: librustyaxe, librrprotocol, librustyrig'
    ((RRPK_CFG_SERVER)) && echo '  Target: server'
    ((RRPK_CFG_CLIENT)) && echo '  Target: client'
    ((RRPK_CFG_FWDSP)) && echo '  Shared: GStreamer FWDSP DSP worker'
    ((RRPK_CFG_LV2DSP)) && echo '  Shared: native LV2 (rrlv2dsp)'
    ((RRPK_CFG_PULSE)) && echo '  Shared: PulseAudio'
    ((RRPK_CFG_ALSA)) && echo '  Shared: ALSA'
    ((RRPK_CFG_BRIDGE)) && echo '  Add-on: rrbridge'
    ((RRPK_CFG_MODEMS)) && echo '  Add-on: modem workers'
    ((RRPK_CFG_MODEMS_GPL3)) && echo '  Add-on: GPLv3 modem workers'
    ((RRPK_CFG_CALLSIGN)) && echo '  Add-on: callsign lookup'
    if ((RRPK_CFG_SERVER)); then
        ((RRPK_CFG_SERVER_HAMLIB)) && echo '  Server: Hamlib'
        ((RRPK_CFG_SERVER_GPSD)) && echo '  Server: GPSD'
        ((RRPK_CFG_SERVER_GPIO)) && echo '  Server: GPIO'
        ((RRPK_CFG_SERVER_SBITX)) && echo '  Server: native sBitx (DE / V2+, experimental RX; TX gated)'
        ((RRPK_CFG_SERVER_RTLSDR)) && echo '  Server: RTL-SDR'
    fi
    if ((RRPK_CFG_CLIENT)); then
        ((RRPK_CFG_CLIENT_GTK)) && echo '  Client: GTK'
        ((RRPK_CFG_CLIENT_GTK && RRPK_CFG_CLIENT_OPENGL)) && echo '  Client: OpenGL 3D waterfalls (libepoxy)'
        ((RRPK_CFG_CLIENT_RTLSDR)) && echo '  Client: RTL-SDR'
    fi
    echo
}
setup_next_steps() {
    [[ -z ${1:-} ]] || printf '\n%s\n' "$1"
    echo "Next: ./toolkit install  (guided setup, build and install)"
}
setup_dependency_cmd() {
    # Only the selected config location is passed through sudo.
    if [[ -n ${RRPK_CONFIG_FILE:-} ]]; then
        if ((EUID == 0)); then
            printf 'env RRPK_CONFIG_FILE=%q ./toolkit install-deps\n' "$RRPK_CONFIG_FILE"
        else
            printf 'sudo env RRPK_CONFIG_FILE=%q ./toolkit install-deps\n' "$RRPK_CONFIG_FILE"
        fi
    elif ((EUID == 0)); then
        echo './toolkit install-deps'
    else
        echo 'sudo ./toolkit install-deps'
    fi
}
setup_install_dependencies() {
    local missing rc=0 count cmd
    local plan
    plan=$(mktemp "${TMPDIR:-/tmp}/rrpk-deps.XXXXXXXX") || return 1
    # Simulation only. The actual APT operation requires consent below.
    bash packaging/install-deps-deb.sh --list-missing >"$plan" || rc=$?
    if ((rc == 3)); then
        echo "dpkg-dev is needed to enumerate the remaining dependencies." >&2
        rm -f -- "$plan"
        if setup_question "Install dpkg-dev using sudo now?"; then
            if ((EUID == 0)); then
                apt-get install -y --no-remove --no-install-recommends dpkg-dev || return 1
            elif command -v sudo >/dev/null 2>&1; then
                sudo apt-get install -y --no-remove --no-install-recommends dpkg-dev || return 1
            else
                echo "sudo is unavailable. Install dpkg-dev, then rerun ./toolkit menuconfig." >&2
                return 1
            fi
            setup_install_dependencies
            return $?
        fi
        echo "Install dpkg-dev first: sudo apt-get install --no-install-recommends dpkg-dev" >&2
        return 1
    fi
    if ((rc)); then
        rm -f -- "$plan"
        echo "Could not calculate dependencies. No packages were installed." >&2
        echo "Check APT sources, then retry: ./toolkit deps-list" >&2
        return "$rc"
    fi
    count=$(wc -l < "$plan")
    if ((count == 0)); then
        rm -f -- "$plan"
        echo "All selected build dependencies are already satisfied; no sudo needed."
        setup_next_steps
        return 0
    fi
    printf '\nAPT would install or upgrade %s packages for this build:\n' "$count"
    sed 's/^/  /' "$plan"
    rm -f -- "$plan"
    cmd=$(setup_dependency_cmd)
    printf '\nTo install them, run:\n  %s\n' "$cmd"
    if ! setup_question "Install build dependencies now using sudo/APT?"; then
        echo "No packages installed. Run the command above when ready."
        setup_next_steps "Install dependencies before building."
        return 0
    fi
    if ((EUID != 0)) && ! command -v sudo >/dev/null 2>&1; then
        echo "sudo is unavailable. Install it or run the command above as root." >&2
        return 1
    fi
    echo "Installing selected build dependencies..."
    if [[ -n ${RRPK_CONFIG_FILE:-} ]]; then
        if ((EUID == 0)); then
            env RRPK_CONFIG_FILE="$RRPK_CONFIG_FILE" ./toolkit install-deps || return $?
        else
            sudo env RRPK_CONFIG_FILE="$RRPK_CONFIG_FILE" ./toolkit install-deps || return $?
        fi
    elif ((EUID == 0)); then
        ./toolkit install-deps || return $?
    else
        sudo ./toolkit install-deps || return $?
    fi
    echo "Build dependencies installed."
    setup_next_steps
}
setup_install_brew_dependencies() {
    local plan
    plan=$(mktemp "${TMPDIR:-/tmp}/rrpk-brew-deps.XXXXXXXX") || return 1
    if ! bash packaging/install-deps-brew.sh --list-missing >"$plan"; then
        rm -f "$plan"
        echo "Cannot calculate Homebrew dependencies. Check your saved platform selections." >&2
        return 2
    fi
    if [[ ! -s $plan ]]; then
        rm -f "$plan"
        echo "All selected Homebrew SDKs are installed; no sudo required."
        setup_next_steps
        return 0
    fi
    echo "Homebrew would install these selected build dependencies:"
    sed 's/^/  /' "$plan"
    rm -f "$plan"
    echo "Install later using ./toolkit install-deps (no sudo)."
    if setup_question "Install selected dependencies with Homebrew now?"; then
        bash packaging/install-deps-brew.sh || return $?
    fi
    setup_next_steps
}
case "${1:-}" in
    --before)
        # Use previous settings. Fetch never updates an existing checkout.
        setup_sources || :
        ;;
    --after)
        setup_summary
        if ! rrpk_config_require_buildable; then
            echo "This selection is saved for v2.0 planning; no dependencies installed."
            exit 0
        fi
        if ! setup_sources; then
            echo "Dependencies need the selected source checkouts." >&2
            echo "When online, run ./toolkit fetch, then ./toolkit menuconfig." >&2
            exit 0
        fi
        family=$(rrpk_package_family) || exit 1
        case "$family" in
            brew) setup_install_brew_dependencies ;;
            deb) setup_install_dependencies ;;
            *)
                echo "Automatic dependency preview currently supports Debian/Devuan/Ubuntu."
                echo "Install build SDKs using: sudo ./toolkit install-deps"
                setup_next_steps
                ;;
        esac ;;
    *) echo "Usage: bash packaging/menuconfig-setup.sh --before|--after" >&2; exit 2 ;;
esac
