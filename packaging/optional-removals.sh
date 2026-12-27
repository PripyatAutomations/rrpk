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
# these installs may retire ONLY old matching debug symbols after confirmation.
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
    (("$#" > 0)) || return 0
    # The full build already inventoried and approved all optional removals
    # before building. Any later proposal is a changed dependency plan,
    # never another invitation to approve one package at a time.
    if [[ ${RRPK_REMOVALS_PREFLIGHT_DONE:-0} == 1 ]]; then
        echo "APT proposed additional removals after the up-front batch. Refusing:" >&2
        printf '  %s\n' "$@" >&2
        return 1
    fi
    local answer name
    echo "APT proposes removing the following packages to install $source:" >&2
    for name in "$@"; do
        if rrpk_expected_dbgsym_removal "$name"; then
            printf '  REMOVE: %s (old optional debug symbols for updated %s)\n' \
                   "$name" "${name%-dbgsym}" >&2
        else
            printf '  REMOVE: %s (optional component disabled in menuconfig)\n' "$name" >&2
        fi
    done
    echo "No other removals are authorized; APT's transaction will be rechecked." >&2
    echo "The listed packages will be uninstalled; application configuration is not being purged." >&2
    if [[ ${RRPK_CONFIRM_OPTIONAL_REMOVALS:-0} == 1 ]]; then
        echo "Explicit removal approval received from RRPK_CONFIRM_OPTIONAL_REMOVALS=1." >&2
        return 0
    fi
    if [[ ! -r /dev/tty || ! -w /dev/tty ]]; then
        echo "Cannot request approval without a terminal. Review the list above." >&2
        echo "To approve ONLY the validated removals, rerun with RRPK_CONFIRM_OPTIONAL_REMOVALS=1." >&2
        return 1
    fi
    printf 'Remove exactly these packages and proceed? [y/N] ' > /dev/tty
    IFS= read -r answer < /dev/tty || return 1
    [[ $answer == y || $answer == Y || $answer == yes || $answer == YES ]]
}

# Inventory once BEFORE source builds. This is deliberately conservative:
# only installed components explicitly switched off in menuconfig, or
# matching installed debug symbols when that option is off, are candidates.
# No unrelated dependency, application, or SDK package may be removed.
rrpk_optional_removal_preflight() {
    local line name status base source simulation second
    local -a candidates=() actual=() installed=() ordered=()
    while IFS=$'\t' read -r name status; do
        [[ $status == 'install ok installed' ]] || continue
        [[ $name == librustyaxe* || $name == rustyrig* ||
           $name == librrprotocol* || $name == librustyui* ||
           $name == librustyscript* || $name == librustyirc* ||
           $name == librustyrig* || $name == libfwdspmgr* ||
           $name == gmatrix-dbgsym ]] || continue
        rrpk_scope_package "$name" || continue
        if [[ $name == *-dbgsym ]]; then
            ((${RRPK_CFG_DEBUG_SYMBOLS:-0} == 0)) || continue
            base=${name%-dbgsym}
            rrpk_scope_package "$base" || continue
            candidates+=("$name")
        elif rrpk_optional_removal_allowed librustyaxe "$name" ||
             rrpk_optional_removal_allowed rustyrig-rrserver "$name"; then
            candidates+=("$name")
        fi
    done < <(dpkg-query -W -f='${Package}\t${Status}\n' 2>/dev/null)
    (("${#candidates[@]}")) || {
        RRPK_REMOVALS_PREFLIGHT_DONE=1
        return 0
    }
    mapfile -t ordered < <(printf '%s\n' "${candidates[@]}" | LC_ALL=C sort -u)
    echo "Optional package cleanup: reviewing ${#ordered[@]} installed packages before building." >&2
    printf '  REMOVE: %s\n' "${ordered[@]}" >&2
    echo "Configuration files will be retained (APT remove, not purge)." >&2
    if ! simulation=$(LC_ALL=C rrpk_as_root apt-get --assume-no --no-install-recommends \
          --simulate remove -- "${ordered[@]}"); then
        echo "APT cannot safely simulate this cleanup; no removals attempted." >&2
        return 1
    fi
    while IFS= read -r line; do
        [[ $line == 'Remv '* || $line == 'Purg '* ]] || continue
        name=${line#* };name=${name%% *}
        actual+=("$name")
    done <<< "$simulation"
    local planned_actual planned_expected
    planned_actual=$(printf '%s\n' "${actual[@]}" | LC_ALL=C sort -u)
    planned_expected=$(printf '%s\n' "${ordered[@]}" | LC_ALL=C sort -u)
    if [[ $planned_actual != "$planned_expected" ]]; then
        echo "APT would remove additional dependencies or change the selection; refusing:" >&2
        grep -E '^(Remv |Purg )' <<< "$simulation" >&2 || true
        return 1
    fi
    if [[ ${RRPK_CONFIRM_OPTIONAL_REMOVALS:-0} != 1 ]]; then
        if [[ ! -r /dev/tty || ! -w /dev/tty ]]; then
            echo "Approval requires a terminal; or use RRPK_CONFIRM_OPTIONAL_REMOVALS=1 after reviewing the list." >&2
            return 1
        fi
        local reply
        printf 'Remove these %d packages once, before building? [y/N] ' "${#ordered[@]}" >/dev/tty
        IFS= read -r reply </dev/tty || return 1
        [[ $reply == y || $reply == Y || $reply == yes || $reply == YES ]] || return 1
    fi
    if ! second=$(LC_ALL=C rrpk_as_root apt-get --assume-no --no-install-recommends \
          --simulate remove -- "${ordered[@]}"); then
        echo "APT removal recheck failed; nothing removed." >&2
        return 1
    fi
    [[ $second == "$simulation" ]] || {
        echo "APT plan changed since approval; no packages removed." >&2
        return 1
    }
    rrpk_as_root env DEBIAN_FRONTEND=noninteractive apt-get remove -y \
        --no-install-recommends -- "${ordered[@]}" || return 1
    RRPK_REMOVALS_PREFLIGHT_DONE=1
    echo "Up-front optional package removal complete; continuing with package builds." >&2
}
