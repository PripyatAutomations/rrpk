#!/usr/bin/env bash
# rrpk build feature plan. Settings are data, not executable shell code.
# This file may be sourced by build, update, clean, and dependency helpers.
# Use the number of CPUs available to this build, when detectable.
# nproc honors Linux affinity/cpuset limits; getconf/sysctl are portable
# alternatives. Retain a small fallback if none can report a usable count.
rrpk_config_cpu_jobs() {
    local count=''
    if command -v nproc >/dev/null 2>&1; then
        count=$(nproc 2>/dev/null) || count=''
    fi
    if [[ ! $count =~ ^[1-9][0-9]*$ ]] && command -v getconf >/dev/null 2>&1; then
        count=$(getconf _NPROCESSORS_ONLN 2>/dev/null) || count=''
    fi
    if [[ ! $count =~ ^[1-9][0-9]*$ ]] && command -v sysctl >/dev/null 2>&1; then
        count=$(sysctl -n hw.ncpu 2>/dev/null) || count=''
    fi
    [[ $count =~ ^[1-9][0-9]*$ ]] || count=4
    printf '%s\n' "$count"
}
rrpk_config_defaults() {
    RRPK_CFG_COLLECTION=dev  # Rolling remote default branches (main/master)
    RRPK_CFG_SERVER=1
    RRPK_CFG_CLIENT=1
    RRPK_CFG_ESP32=0
    RRPK_CFG_PULSE=1
    RRPK_CFG_ALSA=1
    RRPK_CFG_FWDSP=1
    RRPK_CFG_LV2DSP=1  # Native Lilv child process, independent of GStreamer
    RRPK_CFG_BRIDGE=1
    RRPK_CFG_MODEMS=1
    RRPK_CFG_MODEMS_GPL3=1
    RRPK_CFG_GPL3_DOMINO=1
    RRPK_CFG_GPL3_CONTESTIA=1
    RRPK_CFG_GPL3_THROB=1
    RRPK_CFG_GPL3_OLIVIA=1
    RRPK_CFG_GPL3_PSK=1
    RRPK_CFG_GPL3_IFKP=1
    RRPK_CFG_GPL3_FSQ=1
    RRPK_CFG_GPL3_RSID=1
    RRPK_CFG_GPL3_PI4=1
    RRPK_CFG_GPL3_WSPR=1
    RRPK_CFG_MODEM_TX=0  # Experimental intent only: runtime TX remains gated
    RRPK_CFG_MODEM_FT8=1
    RRPK_CFG_MODEM_FT4=1
    RRPK_CFG_MODEM_WEFAX=1
    RRPK_CFG_MODEM_APRS=1
    RRPK_CFG_MODEM_MULTIMON=1
    RRPK_CFG_MODEM_RTTY=1
    RRPK_CFG_MODEM_HELL=1
    RRPK_CFG_MODEM_MFSK=1
    RRPK_CFG_MODEM_NAVTEX=1
    RRPK_CFG_MODEM_THOR=1
    RRPK_CFG_MODEM_CW=1
    RRPK_CFG_MODEM_TIME=1
    RRPK_CFG_MODEM_SSTV=1
    RRPK_CFG_MODEM_MODEM73=0
    RRPK_CFG_MODEM_MERCURY=0
    RRPK_CFG_MODEM_DATA2G=0
    RRPK_CFG_MODEM_FMLINK=0  # Optional Python/MIT adapter, never automatic
    RRPK_CFG_MODEM_ACARS=0  # Optional external acarsdec wrapper
    RRPK_CFG_CALLSIGN=1
    RRPK_CFG_SERVER_HAMLIB=1
    RRPK_CFG_SERVER_GPSD=1
    RRPK_CFG_SERVER_UDEV=1
    RRPK_CFG_SERVER_GPIO=0
    RRPK_CFG_SERVER_SBITX=0
    RRPK_CFG_SERVER_RTLSDR=1
    RRPK_CFG_SERVER_HTTP=1
    RRPK_CFG_HTTP_CURL=1
    RRPK_CFG_CLIENT_GTK=1
    RRPK_CFG_CLIENT_OPENGL=1 # GPU 3D waterfalls (requires GTK + libepoxy)
    RRPK_CFG_CLIENT_CODECS=1
    RRPK_CFG_CLIENT_RTLSDR=1
    RRPK_CFG_OPT_NOTIFY=0      # libnotify SDK for optional GTK desktop notifications
    RRPK_CFG_OPT_HAMRADIO_FILES=0 # Offline DXCC/prefix database
    RRPK_CFG_OPT_HAMLIB_TOOLS=0  # rigctl/rigctld diagnostics
    RRPK_CFG_OPT_GPSD_TOOLS=0    # GPSD command-line tools
    RRPK_CFG_OPT_RTLSDR_TOOLS=0  # rtl_test and other USB tuner diagnostics
    RRPK_CFG_OPT_ALSA_TOOLS=0    # aplay/arecord/amixer
    RRPK_CFG_OPT_DEBUG_TOOLS=0   # gdb/strace
    RRPK_CFG_DEBUG_SYMBOLS=0  # Optional Debian -dbgsym packages
    RRPK_CFG_JOBS=$(rrpk_config_cpu_jobs) # Default total compiler budget = available CPUs
    RRPK_CFG_LOAD=inherit     # inherit, unlimited, or positive load average
    if [[ $(uname -s) == Darwin ]]; then
        # Hardware and Linux-only backends are opt-in on macOS. CoreAudio
        # remains the native default; Hamlib is supported when requested.
        RRPK_CFG_PULSE=0
        RRPK_CFG_ALSA=0
        RRPK_CFG_SERVER_HAMLIB=0
        RRPK_CFG_SERVER_GPSD=0
        RRPK_CFG_SERVER_UDEV=0
        RRPK_CFG_SERVER_GPIO=0
        RRPK_CFG_SERVER_RTLSDR=0
        RRPK_CFG_CLIENT_RTLSDR=0
        # Add-on worker repositories are not part of the native Darwin
        # build chain yet; never silently claim to have built them.
        RRPK_CFG_BRIDGE=0
        RRPK_CFG_MODEMS=0
        RRPK_CFG_MODEMS_GPL3=0
        RRPK_CFG_CALLSIGN=0
    fi
}
rrpk_config_keys() {
    printf '%s\n' COLLECTION SERVER CLIENT ESP32 PULSE ALSA FWDSP LV2DSP BRIDGE MODEMS MODEMS_GPL3 CALLSIGN \
        SERVER_HAMLIB SERVER_GPSD SERVER_UDEV SERVER_GPIO SERVER_SBITX SERVER_RTLSDR SERVER_HTTP HTTP_CURL CLIENT_GTK CLIENT_OPENGL CLIENT_CODECS CLIENT_RTLSDR DEBUG_SYMBOLS OPT_NOTIFY OPT_HAMRADIO_FILES OPT_HAMLIB_TOOLS OPT_GPSD_TOOLS OPT_RTLSDR_TOOLS OPT_ALSA_TOOLS OPT_DEBUG_TOOLS JOBS LOAD \
        GPL3_DOMINO GPL3_CONTESTIA GPL3_THROB GPL3_OLIVIA GPL3_PSK GPL3_IFKP GPL3_FSQ GPL3_RSID GPL3_PI4 GPL3_WSPR \
        MODEM_TX MODEM_FT8 MODEM_FT4 MODEM_WEFAX MODEM_APRS MODEM_MULTIMON MODEM_RTTY MODEM_HELL MODEM_MFSK MODEM_NAVTEX MODEM_THOR MODEM_CW MODEM_TIME MODEM_SSTV MODEM_MODEM73 MODEM_MERCURY MODEM_DATA2G MODEM_FMLINK MODEM_ACARS
}
rrpk_config_path() {
    if [[ -n ${RRPK_CONFIG_FILE:-} ]]; then
        printf '%s\n' "$RRPK_CONFIG_FILE"
    else
        local root
        root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
        printf '%s/.rrpk-build.conf\n' "$root"
    fi
}
rrpk_config_load() {
    local file key value line
    rrpk_config_defaults
    file=$(rrpk_config_path) || return 1
    [[ -e $file ]] || return 0
    [[ -f $file && -r $file ]] || { echo "Unreadable build configuration: $file" >&2; return 1; }
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ -z $line || $line == \#* ]] && continue
        [[ $line == *=* ]] || { echo "Malformed build setting in $file: $line" >&2; return 2; }
        key=${line%%=*}
        value=${line#*=}
        # Old saved selections must never resurrect retired Node/WASM
        # adapters. Ignore these three known keys when loading legacy
        # configs; the next menuconfig save omits them permanently.
        case "$key" in
            RRPK_CFG_GPL3_MT63|RRPK_CFG_GPL3_PSKR|RRPK_CFG_GPL3_PSK8)
                continue ;;
        esac
        case "$key" in
            RRPK_CFG_COLLECTION|RRPK_CFG_SERVER|RRPK_CFG_CLIENT|RRPK_CFG_ESP32|RRPK_CFG_PULSE|RRPK_CFG_ALSA|\
            RRPK_CFG_FWDSP|RRPK_CFG_LV2DSP|RRPK_CFG_BRIDGE|RRPK_CFG_MODEMS|RRPK_CFG_MODEMS_GPL3|RRPK_CFG_CALLSIGN|\
            RRPK_CFG_SERVER_HAMLIB|RRPK_CFG_SERVER_GPSD|RRPK_CFG_SERVER_UDEV|RRPK_CFG_SERVER_GPIO|RRPK_CFG_SERVER_SBITX|\
            RRPK_CFG_SERVER_RTLSDR|RRPK_CFG_SERVER_HTTP|RRPK_CFG_HTTP_CURL|RRPK_CFG_CLIENT_GTK|RRPK_CFG_CLIENT_OPENGL|RRPK_CFG_CLIENT_CODECS|RRPK_CFG_CLIENT_RTLSDR|RRPK_CFG_DEBUG_SYMBOLS|RRPK_CFG_OPT_NOTIFY|RRPK_CFG_OPT_HAMRADIO_FILES|RRPK_CFG_OPT_HAMLIB_TOOLS|RRPK_CFG_OPT_GPSD_TOOLS|RRPK_CFG_OPT_RTLSDR_TOOLS|RRPK_CFG_OPT_ALSA_TOOLS|RRPK_CFG_OPT_DEBUG_TOOLS|RRPK_CFG_JOBS|RRPK_CFG_LOAD|\
            RRPK_CFG_GPL3_DOMINO|RRPK_CFG_GPL3_CONTESTIA|RRPK_CFG_GPL3_THROB|RRPK_CFG_GPL3_OLIVIA|RRPK_CFG_GPL3_PSK|\
            RRPK_CFG_GPL3_IFKP|RRPK_CFG_GPL3_FSQ|RRPK_CFG_GPL3_RSID|RRPK_CFG_GPL3_PI4|RRPK_CFG_GPL3_WSPR|\
            RRPK_CFG_MODEM_TX|RRPK_CFG_MODEM_FT8|\
            RRPK_CFG_MODEM_FT4|\
            RRPK_CFG_MODEM_WEFAX|\
            RRPK_CFG_MODEM_APRS|\
            RRPK_CFG_MODEM_MULTIMON|\
            RRPK_CFG_MODEM_RTTY|\
            RRPK_CFG_MODEM_HELL|\
            RRPK_CFG_MODEM_MFSK|\
            RRPK_CFG_MODEM_NAVTEX|\
            RRPK_CFG_MODEM_THOR|\
            RRPK_CFG_MODEM_CW|\
            RRPK_CFG_MODEM_TIME|\
            RRPK_CFG_MODEM_SSTV|\
            RRPK_CFG_MODEM_MODEM73|\
            RRPK_CFG_MODEM_MERCURY|\
            RRPK_CFG_MODEM_DATA2G|\
            RRPK_CFG_MODEM_FMLINK|\
            RRPK_CFG_MODEM_ACARS) ;;
            *) echo "Unknown build setting $key in $file" >&2; return 2 ;;
        esac
        case "$key" in
            RRPK_CFG_COLLECTION)
                [[ $value =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] ||
                    { echo "Invalid collection name in $file: $value" >&2; return 2; } ;;
            RRPK_CFG_JOBS)
                [[ $value =~ ^[1-9][0-9]*$ ]] || { echo "Invalid $key=$value (positive integer required)" >&2; return 2; } ;;
            RRPK_CFG_LOAD)
                [[ $value == inherit || $value == unlimited || $value =~ ^[0-9]+([.][0-9]+)?$ ]] ||
                    { echo "Invalid $key=$value (inherit, unlimited, or numeric limit)" >&2; return 2; } ;;
            *)
                [[ $value == 0 || $value == 1 ]] || { echo "Invalid $key=$value (must be 0 or 1)" >&2; return 2; } ;;
        esac
        printf -v "$key" '%s' "$value"
    done < "$file"
    rrpk_config_validate
}
rrpk_config_validate() {
    [[ ${RRPK_CFG_COLLECTION:-} =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || {
        echo "Invalid collection name" >&2; return 2;
    }
    [[ ${RRPK_CFG_JOBS:-} =~ ^[1-9][0-9]*$ ]] || { echo "Invalid build jobs count" >&2; return 2; }
    [[ ${RRPK_CFG_LOAD:-} == inherit || ${RRPK_CFG_LOAD:-} == unlimited || ${RRPK_CFG_LOAD:-} =~ ^[0-9]+([.][0-9]+)?$ ]] ||
        { echo "Invalid make load average setting" >&2; return 2; }
    if ((RRPK_CFG_ESP32)); then
        echo "ESP32 node firmware is not yet buildable: rustyrig-esp32 has no firmware/Makefile or packaged toolchain." >&2
        echo "Deselect ESP32 in ./toolkit menuconfig; this setting cannot silently succeed." >&2
        return 2
    fi
    if ((!RRPK_CFG_SERVER && !RRPK_CFG_CLIENT)); then
        echo "Select at least one build target (server or client)." >&2
        return 2
    fi
    if ((RRPK_CFG_MODEM_TX && !RRPK_CFG_MODEMS)); then
        echo "Experimental modem TX requires modem workers to be selected." >&2
        return 2
    fi
    for key in MODEM73 MERCURY DATA2G; do
        local name="RRPK_CFG_MODEM_$key"
        if (("${!name}")); then
            echo "$key is registered but has no buildable upstream adapter yet; deselect it." >&2
            return 2
        fi
    done
    return 0
}
# FWDSP is exposed now so the v2.0 build plan has a durable toggle, but
# the current client and server still use it unconditionally. Keep saving
# the intent separate from claiming we can produce a functional package.
rrpk_config_require_buildable() {
    if ((!RRPK_CFG_FWDSP)); then
        echo "FWDSP is disabled in the saved build configuration." >&2
        echo "RustyRig 1.x client/server packages still require rustyrig-fwdsp; building without it is not implemented." >&2
        echo "Run ./toolkit menuconfig and enable FWDSP for now (v2.0 will make this optional)." >&2
        return 2
    fi
    return 0
}
rrpk_config_save() {
    rrpk_config_validate || return
    local path dir tmp key
    path=$(rrpk_config_path) || return
    dir=$(dirname -- "$path")
    mkdir -p -- "$dir"
    tmp=$(mktemp "$dir/.rrpk-conf.XXXXXXXX") || return
    {
        echo '# rrpk build selection; use ./toolkit config or ./toolkit menuconfig to edit'
        for key in $(rrpk_config_keys); do
            local name="RRPK_CFG_$key"
            printf '%s=%s\n' "$name" "${!name}"
        done
    } > "$tmp"
    chmod 0600 "$tmp"
    mv -f -- "$tmp" "$path"
}
# Cache/install freshness includes the selected feature set, not just the
# source commit. Switching off an optional binary must never offer stale
# built packages from a previous (broader) menu selection.
rrpk_config_signature() {
    local key var
    {
        for key in $(rrpk_config_keys); do
            # Build resource limits affect scheduling, not source binaries.
            [[ $key != JOBS && $key != LOAD && $key != OPT_* ]] || continue
            var="RRPK_CFG_$key"
            printf '%s=%s\n' "$key" "${!var}"
        done
        printf 'scope=%s\nbackends=%s\nheadless=%s\ntestdata=%s\n' \
            "${RRPK_SCOPE:-}" "${RRPK_AUDIO_BACKENDS:-}" \
            "${RRPK_HEADLESS_AUDIO:-0}" "${RRPK_WITH_TESTDATA:-0}"
    } | sha256sum | cut -d' ' -f1
}
# One authoritative source package plan. Never fetch or compile a source
# exclusively because it exists in .modules or was built in a past run.
rrpk_config_modules() {
    printf '%s\n' librustyaxe librustyrig-patchbay librrprotocol librustyrig
    ((RRPK_CFG_CALLSIGN)) && printf '%s\n' callsign-lookup
    ((RRPK_CFG_SERVER)) && printf '%s\n' rustyrig-rrserver
    ((RRPK_CFG_CLIENT)) && printf '%s\n' rustyrig-client
    ((RRPK_CFG_BRIDGE)) && printf '%s\n' rustyrig-rrbridge
    ((RRPK_CFG_MODEMS)) && printf '%s\n' rustyrig-modems
    return 0
}
# Modules selected independently of the client/server scope.
rrpk_config_optional_modules() {
    ((RRPK_CFG_MODEMS_GPL3)) && printf '%s\n' rustyrig-modems-gpl3
    [[ ${RRPK_WITH_TESTDATA:-0} == 1 ]] && printf '%s\n' rustyrig-testdata
    return 0
}
# Build profiles are native Debian syntax, not a hand-written gcc flag set.
rrpk_config_profiles() {
    local module=$1 result=()
    case "$module" in
        librustyrig)
            ((RRPK_CFG_LV2DSP)) || result+=(pkg.rustyrig.no-lv2)
            ;;
        librustyaxe)
            if (( !RRPK_CFG_CLIENT )); then
                result+=(pkg.librustyaxe.noui)
            elif (( !RRPK_CFG_CLIENT_GTK )); then
                result+=(pkg.librustyaxe.nogtk)
            fi
            ((RRPK_CFG_HTTP_CURL)) || result+=(pkg.librustyaxe.no-http-curl)
            # Audio backend profiles are resolved by rrpk_audio_build_profiles,
            # which also preserves installed backend packages on upgrade.
            ;;
        rustyrig-rrserver)
            if ((RRPK_CFG_SERVER_HAMLIB)); then result+=(pkg.rustyrig.hamlib)
            else result+=(pkg.rustyrig.no-hamlib); fi
            ((RRPK_CFG_SERVER_GPSD)) || result+=(pkg.rustyrig.no-gpsd)
            ((RRPK_CFG_SERVER_UDEV)) || result+=(pkg.rustyrig.no-udev)
            if ((RRPK_CFG_SERVER_GPIO || RRPK_CFG_SERVER_SBITX)); then result+=(pkg.rustyrig.gpio)
            else result+=(pkg.rustyrig.no-gpio); fi
            ((RRPK_CFG_SERVER_SBITX)) && result+=(pkg.rustyrig.sbitx)
            ((RRPK_CFG_SERVER_RTLSDR)) || result+=(pkg.rustyrig.no-rtlsdr)
            ((RRPK_CFG_SERVER_HTTP)) || result+=(pkg.rustyrig.no-http-helpers)
            ;;
        rustyrig-client)
            ((RRPK_CFG_CLIENT_GTK)) || result+=(pkg.rustyrig.no-gtk)
            ((RRPK_CFG_CLIENT_OPENGL)) || result+=(pkg.rustyrig.no-opengl)
            ((RRPK_CFG_CLIENT_CODECS)) || result+=(pkg.rustyrig.no-codecs)
            ((RRPK_CFG_CLIENT_RTLSDR)) || result+=(pkg.rustyrig.no-rtlsdr)
            ;;
        rustyrig-modems-gpl3)
            local modem key
            for modem in domino contestia throb olivia psk ifkp fsq rsid pi4 wspr; do
                key="RRPK_CFG_GPL3_${modem^^}"
                (("${!key}")) || result+=("pkg.rustyrig.gpl3.no-$modem")
            done
            ;;
        rustyrig-modems)
            local modem key
            for modem in ft8 ft4 wefax aprs multimon rtty hell mfsk navtex thor cw time sstv fmlink acars; do
                key="RRPK_CFG_MODEM_${modem^^}"
                (("${!key}")) || result+=("pkg.rustyrig.modem.no-$modem")
            done
            # A build opt-in is NOT a TX authorization grant. Runtime enforces
            # engine review, permission, wiring, PTT lease and rig echo.
            ((RRPK_CFG_MODEM_TX)) && result+=(pkg.rustyrig.modem.experimental-tx)
            ;;
        rustyrig-rrbridge)
            # Both applications use the same private rrsdr subprocess.
            # Omit its hardware SDK/package unless at least one selected
            # frontend requests local RTL-SDR support.
            if (((!RRPK_CFG_SERVER || !RRPK_CFG_SERVER_RTLSDR) &&
                 (!RRPK_CFG_CLIENT || !RRPK_CFG_CLIENT_RTLSDR))); then
                result+=(pkg.rustyrig.no-rtlsdr)
            fi
            ;;
    esac
    printf '%s\n' "${result[*]}"
}
