#!/usr/bin/env bash
# Exact, opt-in cleanup of optional Debian packages disabled in menuconfig.
# Source this file only after build-config.sh has loaded RRPK_CFG_* settings.
rrpk_optional_removal_allowed() {
    local source=$1 package=$2
    if [[ $source == librustyaxe ]]; then
        case "$package" in
            librustyaxe-http-curl|librustyaxe-http-curl-dbgsym)
                [[ ${RRPK_CFG_HTTP_CURL:-1} == 0 ]] ;;
            *) return 1 ;;
        esac
        return
    fi
    [[ $source == rustyrig-rrserver ]] || return 1
    case "$package" in
        rustyrig-server-gpiod|rustyrig-server-gpiod-dbgsym)
            [[ ${RRPK_CFG_SERVER_GPIO:-1} == 0 ]] ;;
        rustyrig-server-gpsd|rustyrig-server-gpsd-dbgsym)
            [[ ${RRPK_CFG_SERVER_GPSD:-1} == 0 ]] ;;
        rustyrig-server-hamlib|rustyrig-server-hamlib-dbgsym)
            [[ ${RRPK_CFG_SERVER_HAMLIB:-1} == 0 ]] ;;
        rustyrig-server-directory-http|rustyrig-server-directory-http-dbgsym|\
        rustyrig-server-mesh-enroll|rustyrig-server-mesh-enroll-dbgsym)
            [[ ${RRPK_CFG_SERVER_HTTP:-1} == 0 ]] ;;
        *) return 1 ;;
    esac
}

# Old auto-generated debug symbols depend on an exact version of their base
# binary. When menuconfig disables them, upgrading that binary makes APT
# remove the old -dbgsym. Allow ONLY a debug package whose corresponding
# base binary is actually part of this same local installation transaction.
# Callers provide RRPK_INSTALL_BASE_PACKAGES from the verified .deb set.
rrpk_expected_dbgsym_removal() {
    local package=$1 base item
    [[ ${RRPK_CFG_DEBUG_SYMBOLS:-0} == 0 && $package == *-dbgsym ]] || return 1
    base=${package%-dbgsym}
    for item in "${RRPK_INSTALL_BASE_PACKAGES[@]:-}"; do
        [[ $item == "$base" ]] && return 0
    done
    return 1
}

# Reuse for cached/deferred package installs: unlike disabled backend modules,
# those installs can auto-retire ONLY old matching debug symbols.
rrpk_dbgsym_only_plan() {
    local simulation=$1 line package
    local -n result=$2
    result=()
    while IFS= read -r line; do
        [[ $line == 'Remv '* || $line == 'Purg '* ]] || continue
        package=${line#* }
        package=${package%% *}
        if ! rrpk_expected_dbgsym_removal "$package"; then
            echo "Refusing unexpected removal: $package" >&2
            return 1
        fi
        result+=("$package")
    done <<< "$simulation"
}

rrpk_optional_removal_plan() {
    local source=$1 simulation=$2 line package
    local -n result=$3
    result=()
    while IFS= read -r line; do
        [[ $line == 'Remv '* || $line == 'Purg '* ]] || continue
        package=${line#* }
        package=${package%% *}
        if ! rrpk_expected_dbgsym_removal "$package" &&
           ! rrpk_optional_removal_allowed "$source" "$package"; then
            echo "Refusing unexpected removal: $package" >&2
            return 1
        fi
        result+=("$package")
    done <<< "$simulation"
}

rrpk_optional_removal_confirm() {
    local source=$1; shift
    local answer
    echo "The following old optional packages are disabled in menuconfig:" >&2
    printf '  REMOVE: %s\n' "$@" >&2
    echo "APT must remove them to upgrade $source without version conflicts." >&2
    echo "This removes only the listed packages, not RustyRig configuration or user data." >&2
    if [[ ${RRPK_CONFIRM_OPTIONAL_REMOVALS:-0} == 1 ]]; then
        echo "Explicit optional-package removal approval received." >&2
        return 0
    fi
    if [[ ! -r /dev/tty ]]; then
        echo "No interactive terminal. To approve ONLY these optional removals, set RRPK_CONFIRM_OPTIONAL_REMOVALS=1 and retry." >&2
        return 1
    fi
    printf 'Remove these disabled optional packages and continue? [y/N] ' > /dev/tty
    IFS= read -r answer < /dev/tty || return 1
    [[ $answer == y || $answer == Y || $answer == yes || $answer == YES ]]
}
