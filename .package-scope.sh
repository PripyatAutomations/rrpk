# Shared package scope for all rrpk Debian helpers (source this file).
# Select the build's binary-package families; supporting SDKs and fwdsp
# remain shared dependencies in either mode.
rrpk_scope_parse() {
    local server=0 client=0
    RRPK_BUILD_JOBS=''
    RRPK_WITH_TESTDATA=0
    RRPK_AUDIO_BACKENDS=keep  # explicit keep remains a non-removing upgrade
    local audio_explicit=0
    RRPK_HEADLESS_AUDIO=0
    if (($# == 0)); then
        RRPK_SCOPE=all
        RRPK_AUDIO_BACKENDS=both  # normal desktop installs must have host audio
        return 0
    fi
    while (($#)); do
        case "$1" in
            --with-server) server=1 ;;
            --with-client) client=1 ;;
            --all) server=1; client=1 ;;
            --with-testdata) RRPK_WITH_TESTDATA=1 ;;
            --headless-audio) RRPK_HEADLESS_AUDIO=1 ;;
            --audio-backends)
                if (($# < 2)); then
                    echo "Missing backend selection after $1" >&2
                    return 2
                fi
                shift
                RRPK_AUDIO_BACKENDS=$1
                audio_explicit=1
                ;;
            --audio-backends=*) RRPK_AUDIO_BACKENDS=${1#*=}; audio_explicit=1 ;;
            -j|--jobs)
                if (($# < 2)); then
                    echo "Missing job count after $1" >&2
                    return 2
                fi
                shift
                RRPK_BUILD_JOBS=$1
                ;;
            -j*|--jobs=*)
                RRPK_BUILD_JOBS=${1#-j}
                RRPK_BUILD_JOBS=${RRPK_BUILD_JOBS#--jobs=}
                ;;
            -h|--help)
                printf 'Usage: %s [--all | --with-server | --with-client] [--with-testdata] [--headless-audio] [--audio-backends=keep|pulse|alsa|both|none] [-jN | -j N | --jobs=N]\n' "${0##*/}"
                return 10 ;;
            *)
                printf 'Unknown option: %s\n' "$1" >&2
                printf 'Usage: %s [--all | --with-server | --with-client] [-jN | -j N | --jobs=N]\n' "${0##*/}" >&2
                return 2 ;;
        esac
        shift
    done
    case "$RRPK_AUDIO_BACKENDS" in
        keep|pulse|alsa|both|none) ;;
        *) echo "Invalid --audio-backends=$RRPK_AUDIO_BACKENDS (expected keep/pulse/alsa/both/none)" >&2; return 2 ;;
    esac
    if [[ -n $RRPK_BUILD_JOBS && ! $RRPK_BUILD_JOBS =~ ^[1-9][0-9]*$ ]]; then
        printf 'Invalid job count: %s (expected a positive integer)\n' "$RRPK_BUILD_JOBS" >&2
        return 2
    fi
    if ((server && client)); then RRPK_SCOPE=all
    elif ((server)); then RRPK_SCOPE=server
    elif ((client)); then RRPK_SCOPE=client
    else RRPK_SCOPE=all
    fi
    # The former default 'keep' installed no backends on a fresh machine.
    # Desktop/all builds already request both SDKs in install-deps-deb.sh.
    # Headless server stays minimal; explicit keep/none/pulse/alsa wins.
    if (( ! audio_explicit )); then
        if [[ $RRPK_SCOPE == server && $RRPK_HEADLESS_AUDIO == 1 ]]; then
            RRPK_AUDIO_BACKENDS=keep
        else
            RRPK_AUDIO_BACKENDS=both
        fi
    fi
    if ((RRPK_HEADLESS_AUDIO)) && [[ $RRPK_SCOPE != server ]]; then
        echo "--headless-audio requires --with-server (not client/all)" >&2
        return 2
    fi
}
rrpk_scope_package() {
    local name=$1
    case "$name" in
        rustyrig-server|rustyrig-server-*) [[ "$RRPK_SCOPE" != client ]] ;;
        rustyrig-client|rustyrig-client-*|gmatrix) [[ "$RRPK_SCOPE" != server ]] ;;
        *) return 0 ;;  # shared SDKs, common, DSP, modems, bridge
    esac
}
rrpk_scope_profile() {
    case "$RRPK_SCOPE" in
        server) printf '%s' pkg.rustyrig.server-only
                if ((RRPK_HEADLESS_AUDIO)); then printf ' %s' pkg.rustyrig.headless-audio; fi ;;
        client) printf '%s' pkg.rustyrig.client-only ;;
    esac
}

# Backend packages are individually optional. Explicit selections ADD a
# backend; already-installed packages are still upgraded in lockstep with
# librustyaxe1, preventing APT dependency conflicts or unwanted removal.
# "none" means install no NEW audio backends, never uninstall existing ones.
rrpk_audio_package_selected() {
    local package=$1
    case "$package" in
        librustyaxe-pulseaudio)
            case "$RRPK_AUDIO_BACKENDS" in
                pulse|both) return 0 ;;
            esac
            # Preserve this installed package on an ALSA-only upgrade.
            [[ $(dpkg-query -W -f='${Status}' librustyaxe-pulseaudio 2>/dev/null || :) == 'install ok installed' ]]
            ;;
        librustyaxe-alsa)
            case "$RRPK_AUDIO_BACKENDS" in
                alsa|both) return 0 ;;
            esac
            [[ $(dpkg-query -W -f='${Status}' librustyaxe-alsa 2>/dev/null || :) == 'install ok installed' ]]
            ;;
        *) return 0 ;;
    esac
}

rrpk_audio_build_profiles() {
    local profiles=()
    rrpk_audio_package_selected librustyaxe-pulseaudio || profiles+=(pkg.librustyaxe.no-pulse)
    rrpk_audio_package_selected librustyaxe-alsa || profiles+=(pkg.librustyaxe.no-alsa)
    printf '%s' "${profiles[*]}"
}
