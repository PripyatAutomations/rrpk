#!/usr/bin/env bash
# Optional interactive front end; whiptail is the libnewt tool used by
# Debian's dialog/debconf frontend. Never required for unattended builds.
set -euo pipefail
cd "$(dirname -- "$0")/.."
. packaging/build-config.sh
. packaging/manager.sh
rrpk_config_load
# Never update source trees before the user chooses a collection.
# Share the exact rrpk-only updater and restart contract with update-all.
if [[ ${RRPK_MENUCONFIG_SKIP_SETUP:-0} != 1 &&
      ${RRPK_MENUCONFIG_SKIP_UPDATE:-0} != 1 ]]; then
    . scripts/rrpk-update-impact.sh
    . scripts/rrpk-self-update.sh
    rrpk_update_toolkit || exit $?
fi
# Interactive launchers frequently redirect stdin or stderr (tee, wrappers,
# IDEs), even when a real controlling TTY is available. Use /dev/tty rather
# than requiring the inherited standard streams to be terminals.
if ! (: </dev/tty >/dev/tty) 2>/dev/null; then
    echo "menuconfig needs a controlling terminal (/dev/tty). For CI, write .rrpk-build.conf with 0/1 settings." >&2
    exit 2
fi
if [[ $(uname -s) == Darwin ]] && command -v brew >/dev/null 2>&1; then
    export PATH="$(brew --prefix newt)/bin:$PATH"
fi
if ! command -v whiptail >/dev/null 2>&1; then
    echo "The menu uses whiptail (libnewt). It is optional for noninteractive builds." >&2
    install=()
    if command -v apt-get >/dev/null 2>&1; then
        install=(apt-get install -y --no-install-recommends whiptail)
    elif [[ $(uname -s) == Darwin ]] && command -v brew >/dev/null 2>&1; then
        install=(brew install newt)
    elif command -v dnf >/dev/null 2>&1; then
        install=(dnf install -y newt)
    elif command -v pacman >/dev/null 2>&1; then
        install=(pacman -S --needed libnewt)
    fi
    if (("${#install[@]}" == 0)); then
        echo "Install your distribution's whiptail/libnewt package, then rerun ./toolkit menuconfig." >&2
        exit 2
    fi
    printf 'Install it now using %s? [y/N] ' "${install[*]}" >/dev/tty
    read -r answer </dev/tty || exit 2
    case "$answer" in
        y|Y|yes|YES)
            if [[ ${install[0]} == brew ]]; then
                "${install[@]}" || exit $?
            elif ((EUID == 0)); then
                "${install[@]}" || exit $?
            else
                command -v sudo >/dev/null 2>&1 || {
                    echo 'sudo is unavailable; install whiptail using your system package manager.' >&2
                    exit 2
                }
                sudo -- "${install[@]}" || exit $?
            fi ;;
        *) echo 'No changes made. Install whiptail manually, then rerun ./toolkit menuconfig.' >&2; exit 2 ;;
    esac
    command -v whiptail >/dev/null 2>&1 || {
        echo 'whiptail was not installed successfully.' >&2
        exit 2
    }
fi
# No source fetch or checkout switch before the collection is chosen.
# Whiptail paints to stdout and writes selections to stderr by default.
# NEVER call whiptail inside $(...): that captures the screen instead of
# displaying it, and an interrupted curses session can leave a blue terminal.
# Keep the screen on /dev/tty and send only the selection data to fd 3.
menu_choices=$(mktemp "${TMPDIR:-/tmp}/rrpk-menuconfig.XXXXXXXX") || exit 1
menu_tty_state=$(stty -g </dev/tty 2>/dev/null || true)
menu_cleanup() {
    local rc=$?
    trap - EXIT INT TERM HUP
    rm -f -- "$menu_choices"
    if [[ -n $menu_tty_state ]]; then
        stty "$menu_tty_state" </dev/tty 2>/dev/null || stty sane </dev/tty 2>/dev/null || :
    fi
    # Do not gate terminal restoration on stderr, which may be a log file.
    tput sgr0 >/dev/tty 2>/dev/null || :
    tput rmcup >/dev/tty 2>/dev/null || :
    tput cnorm >/dev/tty 2>/dev/null || :
    return "$rc"
}
trap menu_cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

menu_rows=0 menu_cols=0
read -r menu_rows menu_cols < <(stty size </dev/tty 2>/dev/null || echo "0 0")
if ((menu_rows < 15 || menu_cols < 56)); then
    printf 'Menu needs at least a 56-column, 15-row terminal (currently %sx%s). Resize your terminal and retry.\n' \
        "$menu_cols" "$menu_rows" >&2
    exit 2
fi
menu_height=$((menu_rows > 24 ? 21 : menu_rows - 3))
menu_width=$((menu_cols > 84 ? 78 : menu_cols - 4))
menu_list_height=$((menu_height - 8))

menu_checklist() {
    local title=$1 prompt=$2
    shift 2
    : > "$menu_choices"
    whiptail --backtitle "RustyRig rrpk build configuration" --title "$title" \
        --separate-output --output-fd 3 \
        --checklist "$prompt" "$menu_height" "$menu_width" "$menu_list_height" "$@" \
        </dev/tty > /dev/tty 3>"$menu_choices"
}
menu_apply() {
    local selected=$1
    shift
    local key
    for key in "$@"; do
        printf -v "RRPK_CFG_$key" '%s' 0
    done
    while IFS= read -r key; do
        [[ -n $key ]] || continue
        local found=0 candidate
        for candidate in "$@"; do
            if [[ "$key" == "$candidate" ]]; then found=1; break; fi
        done
        ((found)) || { echo "Invalid menu selection: $key" >&2; return 2; }
        printf -v "RRPK_CFG_$key" '%s' 1
    done <<< "$selected"
}
flag() { local key="RRPK_CFG_$1"; if ((${!key})); then printf ON; else printf OFF; fi; }
# Source selection is part of the saved menuconfig contract. New installs
# follow each repository's remote default via the built-in dev collection.
menu_collections() {
    local file name choice
    local -a items=()
    local -A listed=()
    shopt -s nullglob
    for file in collections/dev.refs collections/*.refs .rrpk-collections/*.refs; do
        [[ -f $file ]] || continue
        name=${file##*/}
        name=${name%.refs}
        [[ -z ${listed[$name]+x} ]] || continue
        listed[$name]=1
        if [[ $name == dev ]]; then
            items+=("$name" "Rolling development (main/master)")
        elif [[ $file == .rrpk-collections/* ]]; then
            items+=("$name" "Local source collection")
        else
            items+=("$name" "Saved source collection")
        fi
    done
    shopt -u nullglob
    (("${#items[@]}")) || { echo 'Missing collections/dev.refs' >&2; return 2; }
    : > "$menu_choices"
    whiptail --backtitle "RustyRig rrpk build configuration" \
        --title "Source collection" --default-item "$RRPK_CFG_COLLECTION" \
        --menu "Select sources to build (dev follows remote main/master)." \
        "$menu_height" "$menu_width" "$menu_list_height" \
        "${items[@]}" </dev/tty >/dev/tty 2>"$menu_choices" || return $?
    choice=$(< "$menu_choices")
    [[ -n ${listed[$choice]+x} ]] || { echo "Invalid source collection: $choice" >&2; return 2; }
    RRPK_CFG_COLLECTION=$choice
}
menu_collections || exit $?
menu_checklist "1/6: What to build" \
    "Select the targets. Space toggles; Tab moves to Next/Cancel." \
    SERVER "Native RustyRig server" "$(flag SERVER)" \
    CLIENT "GTK/TUI RustyRig client" "$(flag CLIENT)" \
    ESP32 "ESP32 node firmware (NOT YET BUILDABLE)" "$(flag ESP32)" || exit $?
menu_apply "$(< "$menu_choices")" SERVER CLIENT ESP32
if ((RRPK_CFG_ESP32)); then
    whiptail --title "ESP32 unavailable" --msgbox \
      "rustyrig-esp32 has no firmware build system yet. The target is shown for planning, but cannot currently be selected." 11 70 </dev/tty >/dev/tty
    exit 2
fi
if ((!RRPK_CFG_SERVER && !RRPK_CFG_CLIENT)); then
    whiptail --title "No build targets" --msgbox "Choose server or client." 8 48 </dev/tty >/dev/tty
    exit 2
fi
menu_checklist "2/6: Shared / add-on modules" \
    "Select add-ons. FWDSP OFF is saved for v2.0 but cannot build on 1.x." \
    FWDSP "GStreamer DSP worker (required for current 1.x)" "$(flag FWDSP)" \
    LV2DSP "Native LV2 DSP subprocess (Lilv; independently selectable)" "$(flag LV2DSP)" \
    PULSE "PulseAudio/PipeWire-Pulse backend" "$(flag PULSE)" \
    ALSA "ALSA backend" "$(flag ALSA)" \
    HTTP_CURL "Outbound HTTP provider (optional libcurl module)" "$(flag HTTP_CURL)" \
    BRIDGE "rrbridge / SDR bridge workers" "$(flag BRIDGE)" \
    MODEMS "Receive-only modem workers" "$(flag MODEMS)" \
    MODEMS_GPL3 "GPLv3 modem extensions" "$(flag MODEMS_GPL3)" \
    CALLSIGN "Callsign lookup service" "$(flag CALLSIGN)" || exit $?
menu_apply "$(< "$menu_choices")" FWDSP LV2DSP PULSE ALSA HTTP_CURL BRIDGE MODEMS MODEMS_GPL3 CALLSIGN
if [[ $(rrpk_package_family) == deb ]]; then
    menu_checklist "Debian packaging options" \
        "Optional development packages. Debug symbols are unnecessary for normal operation." \
        DEBUG_SYMBOLS "Build and install -dbgsym packages (for GDB)" "$(flag DEBUG_SYMBOLS)" || exit $?
    menu_apply "$(< "$menu_choices")" DEBUG_SYMBOLS
fi
if ((!RRPK_CFG_FWDSP)); then
    whiptail --title "FWDSP (v2.0 planning)" --yesno \
       "FWDSP is required by today's client and server. You may SAVE it unchecked as a future v2.0 plan, but dependency installation and building will stop with an explanation. Save it unchecked anyway?" 12 72 </dev/tty >/dev/tty || exit 1
fi
if ((RRPK_CFG_SERVER)); then
    menu_checklist "3/6: Server modules" \
        "Server add-ons: unchecked modules do not need their development SDKs." \
        SERVER_HAMLIB "Hamlib CAT rig backend" "$(flag SERVER_HAMLIB)" \
        SERVER_GPSD "GPSD provider" "$(flag SERVER_GPSD)" \
        SERVER_UDEV "USB/ALSA hotplug provider (optional libudev)" "$(flag SERVER_UDEV)" \
        SERVER_GPIO "GPIO v2 provider (requires libgpiod >= 2)" "$(flag SERVER_GPIO)" \
        SERVER_RTLSDR "RTL-SDR worker in optional bridge package" "$(flag SERVER_RTLSDR)" \
        SERVER_HTTP "Server catalog fetch and optional mesh enrollment" "$(flag SERVER_HTTP)" || exit $?
    menu_apply "$(< "$menu_choices")" SERVER_HAMLIB SERVER_GPSD SERVER_UDEV SERVER_GPIO SERVER_RTLSDR SERVER_HTTP
fi
if ((RRPK_CFG_CLIENT)); then
    menu_checklist "4/6: Client modules" \
        "TUI is part of the core client. GTK and local RTL-SDR are optional." \
        CLIENT_GTK "GTK desktop frontend and gmatrix" "$(flag CLIENT_GTK)" \
        CLIENT_CODECS "Optional FLAC/Ogg recording codec module" "$(flag CLIENT_CODECS)" \
        CLIENT_RTLSDR "RTL-SDR worker in optional bridge package" "$(flag CLIENT_RTLSDR)" || exit $?
    menu_apply "$(< "$menu_choices")" CLIENT_GTK CLIENT_CODECS CLIENT_RTLSDR
fi
# One modem chooser for both packages. GPLv3 workers remain isolated in
# their own package and are offered here when that add-on is enabled on page 2.
# Descriptions show the known worker license, not a claim about third-party
# upstreams or modes whose licenses have not been established.
if ((RRPK_CFG_MODEMS || RRPK_CFG_MODEMS_GPL3)); then
    modem_keys=()
    modem_items=()
    modem_add() {
        local key=$1 description=$2
        modem_keys+=("$key")
        modem_items+=("$key" "$description" "$(flag "$key")")
    }
    if ((RRPK_CFG_MODEMS)); then
        modem_add MODEM_FT8 "FT8 decoder (GPLv2)"
        modem_add MODEM_FT4 "FT4 decoder (GPLv2)"
        modem_add MODEM_WEFAX "WEFAX fax (GPLv2)"
        modem_add MODEM_APRS "APRS / KISS (GPLv2)"
        modem_add MODEM_MULTIMON "Multimon NG wrapper (GPLv2)"
        modem_add MODEM_RTTY "RTTY (GPLv2)"
        modem_add MODEM_HELL "Hellschreiber (GPLv2)"
        modem_add MODEM_MFSK "MFSK (GPLv2)"
        modem_add MODEM_NAVTEX "NAVTEX / SITOR-B (GPLv2)"
        modem_add MODEM_THOR "THOR (GPLv2)"
        modem_add MODEM_CW "CW decoder (GPLv2)"
        modem_add MODEM_TIME "WWV / time (GPLv2)"
        modem_add MODEM_SSTV "SSTV decoder"
        modem_add MODEM_MODEM73 "MODEM73 (adapter not yet buildable)"
        modem_add MODEM_MERCURY "Mercury (adapter not yet buildable)"
        modem_add MODEM_DATA2G "Data2G (adapter not yet buildable)"
        modem_add MODEM_FMLINK "FMlink KISS RX (MIT; optional Python + 48k)"
        modem_add MODEM_ACARS "ACARS RX (GPLv2; external acarsdec)"
    fi
    if ((RRPK_CFG_MODEMS_GPL3)); then
        modem_add GPL3_DOMINO "DominoEX (GPLv3+)"
        modem_add GPL3_CONTESTIA "Contestia (GPLv3+)"
        modem_add GPL3_THROB "Throb / ThrobX experimental RX (GPLv3+)"
        modem_add GPL3_OLIVIA "Olivia RX / host-gated TX (GPLv3+)"
        modem_add GPL3_PSK "PSK RX / host-gated TX (GPLv3+)"
        modem_add GPL3_IFKP "IFKP experimental RX (GPLv3+)"
        modem_add GPL3_FSQ "FSQ experimental RX (GPLv3+)"
        modem_add GPL3_RSID "RSID mode detection (GPLv3+)"
        modem_add GPL3_PI4 "PI4 beacons experimental RX (GPLv3+)"
        modem_add GPL3_WSPR "WSPR external wsprd (GPLv3+)"
    fi
    menu_checklist "5/6: Modem workers" \
        "Choose workers from the enabled modem packages; known licenses are in ()." \
        "${modem_items[@]}" || exit $?
    menu_apply "$(< "$menu_choices")" "${modem_keys[@]}"
    unset -f modem_add
    if ((RRPK_CFG_MODEMS)); then
        menu_checklist "Modem transmit support" \
            "Experimental build intent only. Runtime TX always needs explicit authorization, wiring, lease and confirmed PTT." \
            MODEM_TX "Enable experimental modem TX build features (UNTESTED)" "$(flag MODEM_TX)" || exit $?
        menu_apply "$(< "$menu_choices")" MODEM_TX
    fi
fi
# Independent, opt-in Debian optional packages. Show only options relevant
# to the selected build targets and enabled backends.
if [[ $(rrpk_package_family) == deb ]]; then
    optional_keys=()
    optional_items=()
    optional_add() {
        local key=$1 description=$2
        optional_keys+=("$key")
        optional_items+=("$key" "$description" "$(flag "$key")")
    }
    if ((RRPK_CFG_CLIENT && RRPK_CFG_CLIENT_GTK)); then
        optional_add OPT_NOTIFY "libnotify-dev: GTK desktop notifications"
    fi
    if ((RRPK_CFG_CLIENT)); then
        optional_add OPT_HAMRADIO_FILES "hamradio-files: offline DXCC/callsign-prefix lookups"
        optional_add OPT_ALSA_TOOLS "alsa-utils: aplay/arecord/amixer diagnostics"
    fi
    if ((RRPK_CFG_SERVER && RRPK_CFG_SERVER_HAMLIB)); then
        optional_add OPT_HAMLIB_TOOLS "libhamlib-utils: rigctl/rigctld CAT diagnostics"
    fi
    if ((RRPK_CFG_SERVER && RRPK_CFG_SERVER_GPSD)); then
        optional_add OPT_GPSD_TOOLS "gpsd-tools: inspect and diagnose GPS receivers"
    fi
    if (( (RRPK_CFG_SERVER && RRPK_CFG_SERVER_RTLSDR) || (RRPK_CFG_CLIENT && RRPK_CFG_CLIENT_RTLSDR) )); then
        optional_add OPT_RTLSDR_TOOLS "rtl-sdr: rtl_test and USB SDR diagnostics"
    fi
    if ((RRPK_CFG_SERVER || RRPK_CFG_CLIENT)); then
        optional_add OPT_DEBUG_TOOLS "gdb + strace: troubleshoot crashes and syscalls"
    fi
    if (("${#optional_keys[@]}")); then
        menu_checklist "Optional packages" \
            "These packages enable extra features/tools; nothing is installed here. Install only after a separate APT preview and approval." \
            "${optional_items[@]}" || exit $?
        menu_apply "$(< "$menu_choices")" "${optional_keys[@]}"
    fi
fi

# Keep machine/load tuning at the end, after feature and package choices.
# Input boxes use a separate result file so Cancel never mutates a value.
menu_numeric_setting() {
    local title=$1 prompt=$2 current=$3 value
    : > "$menu_choices"
    whiptail --backtitle "RustyRig rrpk build configuration" --title "$title" \
        --inputbox "$prompt" 11 "$menu_width" "$current" \
        </dev/tty >/dev/tty 2>"$menu_choices" || return $?
    value=$(< "$menu_choices")
    printf '%s' "$value"
}
jobs_value=$(menu_numeric_setting "Build parallelism" \
    "Maximum compiler jobs across concurrent package builds (positive integer)." \
    "$RRPK_CFG_JOBS") || exit $?
[[ $jobs_value =~ ^[1-9][0-9]*$ ]] || {
    whiptail --title "Invalid job count" --msgbox "Enter a positive integer." 8 52 </dev/tty >/dev/tty
    exit 2
}
RRPK_CFG_JOBS=$jobs_value
load_value=$(menu_numeric_setting "GNU Make load limit" \
    "Enter inherit (system default), unlimited (no load throttle), or a numeric maximum load average." \
    "$RRPK_CFG_LOAD") || exit $?
[[ $load_value == inherit || $load_value == unlimited || $load_value =~ ^[0-9]+([.][0-9]+)?$ ]] || {
    whiptail --title "Invalid load limit" --msgbox "Use inherit, unlimited, or a nonnegative number." 8 60 </dev/tty >/dev/tty
    exit 2
}
RRPK_CFG_LOAD=$load_value

# Match 'collection use'/'collection set NAME': don't persist a new
# active collection until its source selection has succeeded. All selection
# commands write the same RRPK_CFG_COLLECTION in .rrpk-build.conf.
# Restore the terminal before running Git, which may request credentials.
menu_cleanup
if [[ ${RRPK_MENUCONFIG_SKIP_SETUP:-0} != 1 ]]; then
    bash scripts/fetch-all.sh --collection "$RRPK_CFG_COLLECTION" || exit $?
fi
rrpk_config_save || exit $?
echo "Build configuration saved: $(rrpk_config_path)"
echo "Review selections with: ./toolkit config-show"
echo "Active build collection: $RRPK_CFG_COLLECTION"
if [[ ${RRPK_MENUCONFIG_SKIP_SETUP:-0} == 1 ]]; then
    if [[ $(uname -s) == Darwin ]]; then
        echo "Next: ./toolkit install  (guided dependency check, build and install)"
    else
        echo "Next: ./toolkit install  (guided dependency check, build and install)"
    fi
else
    bash packaging/menuconfig-setup.sh --after
fi
