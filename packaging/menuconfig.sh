#!/usr/bin/env bash
# Optional interactive front end; whiptail is the libnewt tool used by
# Debian's dialog/debconf frontend. Never required for unattended builds.
set -euo pipefail
cd "$(dirname -- "$0")/.."
. packaging/build-config.sh
rrpk_config_load
if [[ ! -t 0 || ! -t 2 ]]; then
    echo "menuconfig needs a terminal. For CI, write .rrpk-build.conf with 0/1 settings." >&2
    exit 2
fi
if ! command -v whiptail >/dev/null 2>&1; then
    echo "The menu uses whiptail (libnewt). It is optional for noninteractive builds." >&2
    install=()
    if command -v apt-get >/dev/null 2>&1; then
        install=(apt-get install -y --no-install-recommends whiptail)
    elif command -v dnf >/dev/null 2>&1; then
        install=(dnf install -y newt)
    elif command -v pacman >/dev/null 2>&1; then
        install=(pacman -S --needed libnewt)
    fi
    if (("${#install[@]}" == 0)); then
        echo "Install your distribution's whiptail/libnewt package, then rerun ./toolkit menuconfig." >&2
        exit 2
    fi
    printf 'Install it now using %s? [y/N] ' "${install[*]}" >&2
    read -r answer || exit 2
    case "$answer" in
        y|Y|yes|YES)
            if ((EUID == 0)); then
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
# whiptail sends its drawing to stderr and the selected tags to stdout.
# --separate-output gives one opaque tag per line, avoiding eval or quotes.
menu_checklist() {
    local title=$1 prompt=$2
    shift 2
    whiptail --backtitle "RustyRig rrpk build configuration" --title "$title" \
        --separate-output --output-fd 1 --checklist "$prompt" 21 78 12 "$@"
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
sel=$(menu_checklist "1/4: What to build" \
    "Select the targets. Space toggles; Tab moves to Next/Cancel." \
    SERVER "Native RustyRig server" "$(flag SERVER)" \
    CLIENT "GTK/TUI RustyRig client" "$(flag CLIENT)" \
    ESP32 "ESP32 node firmware (NOT YET BUILDABLE)" "$(flag ESP32)") || exit 1
menu_apply "$sel" SERVER CLIENT ESP32
if ((RRPK_CFG_ESP32)); then
    whiptail --title "ESP32 unavailable" --msgbox \
      "rustyrig-esp32 has no firmware build system yet. The target is shown for planning, but cannot currently be selected." 11 70
    exit 2
fi
if ((!RRPK_CFG_SERVER && !RRPK_CFG_CLIENT)); then
    whiptail --title "No build targets" --msgbox "Choose server or client." 8 48
    exit 2
fi
sel=$(menu_checklist "2/4: Shared / add-on modules" \
    "Select add-ons. FWDSP OFF is saved for v2.0 but cannot build on 1.x." \
    FWDSP "DSP worker (REQUIRED for current client/server)" "$(flag FWDSP)" \
    PULSE "PulseAudio/PipeWire-Pulse backend" "$(flag PULSE)" \
    ALSA "ALSA backend" "$(flag ALSA)" \
    BRIDGE "rrbridge / SDR bridge workers" "$(flag BRIDGE)" \
    MODEMS "Receive-only modem workers" "$(flag MODEMS)" \
    MODEMS_GPL3 "GPLv3 modem extensions" "$(flag MODEMS_GPL3)" \
    CALLSIGN "Callsign lookup service" "$(flag CALLSIGN)") || exit 1
menu_apply "$sel" FWDSP PULSE ALSA BRIDGE MODEMS MODEMS_GPL3 CALLSIGN
if ((!RRPK_CFG_FWDSP)); then
    whiptail --title "FWDSP (v2.0 planning)" --yesno \
       "FWDSP is required by today's client and server. You may SAVE it unchecked as a future v2.0 plan, but dependency installation and building will stop with an explanation. Save it unchecked anyway?" 12 72 || exit 1
fi
if ((RRPK_CFG_SERVER)); then
    sel=$(menu_checklist "3/4: Server modules" \
        "Server add-ons: unchecked modules do not need their development SDKs." \
        SERVER_HAMLIB "Hamlib CAT rig backend" "$(flag SERVER_HAMLIB)" \
        SERVER_GPSD "GPSD provider" "$(flag SERVER_GPSD)" \
        SERVER_GPIO "GPIO v2 provider (requires libgpiod >= 2)" "$(flag SERVER_GPIO)" \
        SERVER_RTLSDR "RTL-SDR receiver support" "$(flag SERVER_RTLSDR)") || exit 1
    menu_apply "$sel" SERVER_HAMLIB SERVER_GPSD SERVER_GPIO SERVER_RTLSDR
fi
if ((RRPK_CFG_CLIENT)); then
    sel=$(menu_checklist "4/4: Client modules" \
        "TUI is part of the core client. GTK and local RTL-SDR are optional." \
        CLIENT_GTK "GTK desktop frontend and gmatrix" "$(flag CLIENT_GTK)" \
        CLIENT_RTLSDR "RTL-SDR receiver support" "$(flag CLIENT_RTLSDR)") || exit 1
    menu_apply "$sel" CLIENT_GTK CLIENT_RTLSDR
fi
rrpk_config_save
echo "Build configuration saved: $(rrpk_config_path)"
echo "Review with: ./toolkit config-show"
if ((RRPK_CFG_FWDSP)); then
    echo "Next: ./toolkit fetch && ./toolkit deps-list && sudo ./install-deps.sh && ./toolkit build"
else
    echo "FWDSP is unchecked for v2.0 planning. To build today, rerun ./toolkit menuconfig and enable it."
fi
