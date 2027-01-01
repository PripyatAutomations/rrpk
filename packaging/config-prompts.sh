#!/usr/bin/env bash
# Plain readline-style build configuration. No whiptail, curses or ANSI UI.
# Writes the same validated .rrpk-build.conf as menuconfig.
set -euo pipefail
cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
. packaging/build-config.sh
. packaging/manager.sh
rrpk_config_load

if ! (: </dev/tty >/dev/tty) 2>/dev/null; then
    echo 'Interactive config requires a controlling terminal (/dev/tty).' >&2
    exit 2
fi

ask_value() {
    local label=$1 current=$2 answer
    while :; do
        printf '%s [%s]: ' "$label" "$current" >/dev/tty
        IFS= read -r answer </dev/tty || {
            echo 'Configuration cancelled; previous settings unchanged.' >&2
            exit 2
        }
        [[ -n $answer ]] || answer=$current
        case "$answer" in q|quit|cancel)
            echo 'Configuration cancelled; previous settings unchanged.' >&2
            exit 2 ;;
        esac
        REPLY=$answer
        return 0
    done
}
ask_bool() {
    local key=$1 desc=$2 current answer
    local var="RRPK_CFG_$key"
    current=${!var}
    while :; do
        ask_value "$desc (y/n, q to cancel)" "$([[ $current == 1 ]] && echo y || echo n)"
        answer=${REPLY,,}
        case "$answer" in
            y|yes|1|on|true) printf -v "$var" '%s' 1; return ;;
            n|no|0|off|false) printf -v "$var" '%s' 0; return ;;
            *) echo 'Enter y or n (Enter keeps the current value).' >/dev/tty ;;
        esac
    done
}
ask_setting() {
    local key=$1 var="RRPK_CFG_$1" label=${2:-}
    [[ -n $label ]] || label=${key//_/ }
    case "$key" in
        COLLECTION|JOBS|LOAD)
            while :; do
                ask_value "$label (q to cancel)" "${!var}"
                case "$key" in
                    COLLECTION) [[ $REPLY =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] ;;
                    JOBS) [[ $REPLY =~ ^[1-9][0-9]*$ ]] ;;
                    LOAD) [[ $REPLY == inherit || $REPLY == unlimited || $REPLY =~ ^[0-9]+([.][0-9]+)?$ ]] ;;
                esac && break
                echo 'Invalid value; try again.' >/dev/tty
            done
            printf -v "$var" '%s' "$REPLY" ;;
        *) ask_bool "$key" "$label" ;;
    esac
}
section() { printf '\n=== %s ===\n' "$*" >/dev/tty; }
section 'RustyRig plain-text configuration'
echo 'Press Enter to keep a value; y/n toggles it; q cancels without saving.' >/dev/tty
echo 'No packages will be installed by this configuration wizard.' >/dev/tty
section 'Source collection'
echo 'Available collections:' >/dev/tty
shopt -s nullglob
declare -A seen_collections=()
for file in collections/*.refs .rrpk-collections/*.refs; do
    name=${file##*/}
    name=${name%.refs}
    [[ -n ${seen_collections[$name]+x} ]] && continue
    seen_collections[$name]=1
    printf '  %s\n' "$name" >/dev/tty
done
shopt -u nullglob
while :; do
    ask_setting COLLECTION 'Source collection'
    if [[ -f ".rrpk-collections/$RRPK_CFG_COLLECTION.refs" ||
          -f "collections/$RRPK_CFG_COLLECTION.refs" ]]; then
        break
    fi
    echo 'Unknown collection. Select one of the listed names.' >/dev/tty
done
section 'Targets and shared components'
for key in SERVER CLIENT PULSE ALSA FWDSP LV2DSP BRIDGE CALLSIGN MODEMS MODEMS_GPL3; do
    ask_setting "$key"
done
if ((RRPK_CFG_SERVER)); then
    section 'Server backends'
    for key in SERVER_HAMLIB SERVER_GPSD SERVER_UDEV SERVER_GPIO SERVER_SBITX SERVER_RTLSDR SERVER_HTTP; do
        ask_setting "$key"
    done
    if ((RRPK_CFG_SERVER_SBITX)); then RRPK_CFG_SERVER_GPIO=1; fi
fi
if ((RRPK_CFG_CLIENT)); then
    section 'Client features'
    for key in CLIENT_GTK CLIENT_OPENGL CLIENT_CODECS CLIENT_RTLSDR; do
        ask_setting "$key"
    done
fi
section 'Shared HTTP provider'
ask_setting HTTP_CURL 'HTTP curl provider'
if ((RRPK_CFG_MODEMS)); then
    section 'Native modem workers'
    for key in MODEM_FT8 MODEM_FT4 MODEM_WEFAX MODEM_APRS MODEM_MULTIMON MODEM_RTTY MODEM_HELL MODEM_MFSK MODEM_NAVTEX MODEM_THOR MODEM_CW MODEM_TIME MODEM_SSTV MODEM_FMLINK MODEM_ACARS MODEM_TX; do
        ask_setting "$key"
    done
fi
if ((RRPK_CFG_MODEMS_GPL3)); then
    section 'GPLv3 modem workers'
    for key in GPL3_DOMINO GPL3_CONTESTIA GPL3_THROB GPL3_OLIVIA GPL3_PSK GPL3_IFKP GPL3_FSQ GPL3_RSID GPL3_PI4 GPL3_WSPR; do
        ask_setting "$key"
    done
fi
if [[ $(rrpk_package_family) == deb ]]; then
    section 'Optional APT packages (separate opt-in installation)'
    for key in OPT_NOTIFY OPT_HAMRADIO_FILES OPT_HAMLIB_TOOLS OPT_GPSD_TOOLS OPT_RTLSDR_TOOLS OPT_ALSA_TOOLS OPT_DEBUG_TOOLS; do
        ask_setting "$key"
    done
fi
section 'Build resources'
ask_setting DEBUG_SYMBOLS 'Debug-symbol packages'
ask_setting JOBS 'Compiler jobs'
ask_setting LOAD 'Maximum load (inherit, unlimited or number)'

# Disallowed/non-buildable settings are always left as loaded; the normal
# config validation rejects them rather than promising working packages.
if ! rrpk_config_validate; then
    echo 'Invalid selection. No settings saved.' >&2
    exit 2
fi
section 'Save and source update'
echo "Configuration: $(rrpk_config_path)" >/dev/tty
echo "Collection: $RRPK_CFG_COLLECTION" >/dev/tty
ask_bool_save() {
    local answer
    while :; do
        ask_value 'Save these settings? (y/n)' y
        case "${REPLY,,}" in
            y|yes) return 0 ;;
            n|no) echo 'Cancelled; previous settings unchanged.'; return 1 ;;
            *) echo 'Please answer y or n.' >/dev/tty ;;
        esac
    done
}
ask_bool_save || exit 0
# Use the same fail-before-save source-selection contract as menuconfig.
# During first-run setup, skip the fetch; its update step owns source refs.
if [[ ${RRPK_MENUCONFIG_SKIP_SETUP:-0} != 1 ]]; then
    bash scripts/fetch-all.sh --collection "$RRPK_CFG_COLLECTION" || {
        echo 'Source selection failed; previous settings unchanged.' >&2
        exit 1
    }
fi
rrpk_config_save
printf 'Build configuration saved: %s\n' "$(rrpk_config_path)"
printf 'Review with: ./toolkit config-show\n'
if [[ ${RRPK_MENUCONFIG_SKIP_SETUP:-0} != 1 ]]; then
    bash packaging/menuconfig-setup.sh --after
fi
