# Shared package scope for all rrpk Debian helpers (source this file).
# Select the build's binary-package families; supporting SDKs and fwdsp
# remain shared dependencies in either mode.
# The optional rrpk menu owns the target/module defaults, not config/ in the
# retired firmware monorepo. Interactive users select targets via menuconfig.
# CI and explicit test-harness compatibility may still supply legacy scopes.
. "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/packaging/build-config.sh"
rrpk_scope_parse() {
    rrpk_config_load || return
    local server=$RRPK_CFG_SERVER client=$RRPK_CFG_CLIENT
    local target_explicit=0
    RRPK_BUILD_JOBS=${RRPK_CFG_JOBS:-4}
    RRPK_BUILD_LOAD=${RRPK_CFG_LOAD:-inherit}
    [[ $RRPK_BUILD_LOAD != inherit ]] || RRPK_BUILD_LOAD=''
    RRPK_PACKAGE_TARGET=''
    RRPK_PACKAGE_BINARY=''
    RRPK_BUILD_DEPENDANTS=0
    RRPK_REF_MODE=''
    RRPK_REF_VALUE=''
    RRPK_WITH_TESTDATA=0
    RRPK_DEFAULT_COLLECTION=${RRPK_CFG_COLLECTION:-dev}
    RRPK_AUDIO_BACKENDS=keep  # explicit keep remains a non-removing upgrade
    local audio_explicit=0
    RRPK_HEADLESS_AUDIO=0
    while (($#)); do
        case "$1" in
            -b|--branch|-t|--tag|-c|--collection|--branch=*|--tag=*|--collection=*)
                if [[ -n $RRPK_REF_MODE ]]; then
                    echo "Choose only one branch, tag, collection or default selection" >&2
                    return 2
                fi
                case "$1" in
                    -b|--branch|--branch=*) RRPK_REF_MODE=branch ;;
                    -t|--tag|--tag=*) RRPK_REF_MODE=tag ;;
                    -c|--collection|--collection=*) RRPK_REF_MODE=collection ;;
                esac
                if [[ $1 == *=* ]]; then
                    RRPK_REF_VALUE=${1#*=}
                else
                    if (($# < 2)); then
                        echo "Missing reference after $1" >&2
                        return 2
                    fi
                    shift
                    RRPK_REF_VALUE=$1
                fi
                if [[ -z $RRPK_REF_VALUE || $RRPK_REF_VALUE == -* ]]; then
                    echo "Invalid reference: $RRPK_REF_VALUE" >&2
                    return 2
                fi ;;
            --default-refs)
                if [[ -n $RRPK_REF_MODE ]]; then
                    echo "Choose only one source reference selection" >&2
                    return 2
                fi
                RRPK_REF_MODE=default ;;
            --with-server|--with-client|--all)
                if [[ ${CI:-} != true && ${RRPK_ALLOW_LEGACY_SCOPE:-0} != 1 ]]; then
                    printf 'The %s option is obsolete for interactive builds.\n' "$1" >&2
                    echo 'Please run ./toolkit menuconfig to select the components to build.' >&2
                    echo 'Then rerun your command without --with-* or --all.' >&2
                    return 2
                fi
                case "$1" in
                    --with-server) if (( !target_explicit )); then server=0; client=0; target_explicit=1; fi; server=1 ;;
                    --with-client) if (( !target_explicit )); then server=0; client=0; target_explicit=1; fi; client=1 ;;
                    --all) server=1; client=1; target_explicit=1 ;;
                esac ;;

            --package|--package=*)
                local package_name=''
                if [[ $1 == *=* ]]; then
                    package_name=${1#*=}
                else
                    (($# >= 2)) || { echo "Missing package name after --package" >&2; return 2; }
                    shift
                    package_name=$1
                fi
                [[ -z $RRPK_PACKAGE_TARGET ]] || { echo "Select only one package" >&2; return 2; }
                case "$package_name" in
                    librustyrig-patchbay-core|librustyrig-patchbay-dev|librustyrig-patchbay-logic|librustyrig-patchbay-routing|librustyrig-patchbay-timers|librustyrig-patchbay-audio|librustyrig-patchbay-dsp|librustyrig-patchbay-filters|librustyrig-patchbay-detectors|librustyrig-patchbay-switches|librustyrig-patchbay-meters|librustyrig-patchbay-generators)
                        RRPK_PACKAGE_TARGET=librustyrig-patchbay
                        RRPK_PACKAGE_BINARY=${package_name#librustyrig-patchbay-}
                        ;;
                    librustyaxe|librrprotocol|callsign-lookup|librustyrig|librustyrig-patchbay|rustyrig-rrserver|rustyrig-client|rustyrig-rrbridge|rustyrig-modems)
                        RRPK_PACKAGE_TARGET=$package_name ;;
                    *) echo "Unsupported package/source target: $package_name" >&2; return 2 ;;
                esac
                ;;
            --with-dependants|--with-dependents)
                RRPK_BUILD_DEPENDANTS=1 ;;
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
            -l|--load-average|--max-load)
                RRPK_BUILD_LOAD=unlimited
                if (($# > 1)) && [[ $2 =~ ^[0-9]+([.][0-9]+)?$ ]]; then
                    shift
                    RRPK_BUILD_LOAD=$1
                fi
                ;;
            -l*|--load-average=*|--max-load=*)
                case "$1" in
                    -l*) RRPK_BUILD_LOAD=${1#-l} ;;
                    *) RRPK_BUILD_LOAD=${1#*=} ;;
                esac
                if [[ ! $RRPK_BUILD_LOAD =~ ^[0-9]+([.][0-9]+)?$ ]]; then
                    echo "Invalid load-average limit: $RRPK_BUILD_LOAD" >&2
                    return 2
                fi
                ;;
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
                printf 'Usage: %s [--with-testdata] [--headless-audio] [--audio-backends=keep|pulse|alsa|both|none] [-jN | -j N | --jobs=N] [-l | -lN] [-b BRANCH | -t TAG | -c COLLECTION | --default-refs]\n' "${0##*/}"
                return 10 ;;
            *)
                printf 'Unknown option: %s\n' "$1" >&2
                printf 'Usage: %s [-jN | -j N | --jobs=N] [-l | -lN] [-b BRANCH | -t TAG | -c COLLECTION | --default-refs]\n' "${0##*/}" >&2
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
    if [[ -n $RRPK_PACKAGE_BINARY && $RRPK_BUILD_DEPENDANTS == 1 ]]; then
        # Building dependent packages also requires the sibling modules.
        RRPK_PACKAGE_BINARY=''
    fi
    if ((!server && !client)); then
        echo "No selected server/client target; run ./toolkit menuconfig." >&2
        return 2
    fi
    if [[ -n $RRPK_PACKAGE_TARGET ]]; then
        local selected_source present=0
        while IFS= read -r selected_source; do
            [[ $selected_source != "$RRPK_PACKAGE_TARGET" ]] || present=1
        done < <(rrpk_config_modules)
        if (( !present )); then
            echo "Target $RRPK_PACKAGE_TARGET is not enabled in menuconfig" >&2
            return 2
        fi
    fi
    # Use saved collection only when no explicit -b/-t/-c/--default-refs
    # overrides it. dev always resolves each remote's default branch.
    if [[ -z $RRPK_REF_MODE ]]; then
        RRPK_REF_MODE=collection
        RRPK_REF_VALUE=${RRPK_DEFAULT_COLLECTION:-dev}
    fi
    RRPK_CFG_SERVER=$server
    RRPK_CFG_CLIENT=$client
    if ((server && client)); then RRPK_SCOPE=all
    elif ((server)); then RRPK_SCOPE=server
    else RRPK_SCOPE=client
    fi
    # The former default 'keep' installed no backends on a fresh machine.
    # Desktop/all builds already request both SDKs in install-deps-deb.sh.
    # Headless server stays minimal; explicit keep/none/pulse/alsa wins.
    if (( ! audio_explicit )); then
        if [[ $RRPK_SCOPE == server && $RRPK_HEADLESS_AUDIO == 1 ]]; then
            RRPK_AUDIO_BACKENDS=keep
        elif ((RRPK_CFG_PULSE && RRPK_CFG_ALSA)); then
            RRPK_AUDIO_BACKENDS=both
        elif ((RRPK_CFG_PULSE)); then
            RRPK_AUDIO_BACKENDS=pulse
        elif ((RRPK_CFG_ALSA)); then
            RRPK_AUDIO_BACKENDS=alsa
        else
            RRPK_AUDIO_BACKENDS=none
        fi
    fi
    # Update the transient build profile to match explicit CLI audio changes.
    # Preserve already installed backend ABI packages via rrpk_audio_package_selected.
    case "$RRPK_AUDIO_BACKENDS" in
        pulse) RRPK_CFG_PULSE=1; RRPK_CFG_ALSA=0 ;;
        alsa) RRPK_CFG_PULSE=0; RRPK_CFG_ALSA=1 ;;
        both) RRPK_CFG_PULSE=1; RRPK_CFG_ALSA=1 ;;
        none) RRPK_CFG_PULSE=0; RRPK_CFG_ALSA=0 ;;
    esac
    if ((RRPK_HEADLESS_AUDIO)) && [[ $RRPK_SCOPE != server ]]; then
        echo "--headless-audio requires a server-only menuconfig selection" >&2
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
rrpk_module_build_profiles() {
    local module=$1 base='' extra=''
    case "$module" in
        librustyaxe) base=$(rrpk_audio_build_profiles) ;;
        librustyrig-patchbay)
            if [[ -n ${RRPK_PACKAGE_BINARY:-} ]]; then
                base="pkg.rrpb.${RRPK_PACKAGE_BINARY}-only"
            fi ;;
        rustyrig-rrserver) base=$(rrpk_scope_profile) ;;
    esac
    extra=$(rrpk_config_profiles "$module")
    printf '%s\n' "${base:+$base}${base:+${extra:+ }}$extra"
}

# GNU Make propagates MAKEFLAGS to recursive builds, including the make
# processes invoked by dpkg-buildpackage and debhelper. Append the explicit
# option so it supersedes inherited load limits without losing other flags.
rrpk_apply_load_limit() {
    case "${RRPK_BUILD_LOAD:-}" in
        '') return 0 ;;
        unlimited) export MAKEFLAGS="${MAKEFLAGS:+$MAKEFLAGS }-l" ;;
        *) export MAKEFLAGS="${MAKEFLAGS:+$MAKEFLAGS }-l$RRPK_BUILD_LOAD" ;;
    esac
}
