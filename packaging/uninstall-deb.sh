#!/bin/bash
# Remove rrpk-owned Debian packages; purge is always an explicit choice.
set -euo pipefail
cd "$(dirname "$0")/.."
. .package-scope.sh
. packaging/report.sh
purging=${RRPK_PURGE:-0}
case "$purging" in 0|1) ;; *) echo "Invalid RRPK_PURGE" >&2; exit 2 ;; esac
if [[ $purging == 1 ]]; then
    rrpk_report_begin 'DEBIAN PURGE'
else
    rrpk_report_begin 'DEBIAN UNINSTALL'
fi
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }
# Remove packages built by rrpk regardless of which targets today's saved
# configuration selects. Never match arbitrary unrelated SDK packages.
rrpk_uninstall_package() {
    local name=${1%%:*}
    case "$name" in
        rustyrig-*|gmatrix|gmatrix-dbgsym|callsign-lookup|callsign-lookup-*|\
        librustyaxe*|librustyrig*|librustyui*|librustyirc*|\
        librustyscript*|librrprotocol*|libfwdspmgr*|librrpb*|\
        librrpatchbay*) return 0 ;;
        *) return 1 ;;
    esac
}
RRPK_REPORT_STAGE='discovering RustyRig packages'
inventory=$(dpkg-query -W -f='${binary:Package}\t${db:Status-Status}\n')
installed=()
declare -A owners=()
while IFS=$'\t' read -r package status; do
    [[ -n $package ]] || continue
    rrpk_uninstall_package "$package" || continue
    name=${package%%:*}
    owners["$name"]=1
    case "$status" in
        installed|unpacked|half-configured|half-installed|triggers-awaited|triggers-pending)
            installed+=("$package") ;;
        config-files) [[ $purging == 1 ]] && installed+=("$package") ;;
    esac
done <<< "$inventory"
# Include known Debian binary package names from source controls so debconf
# remnants can be found after dpkg has forgotten the package itself.
while IFS= read -r file; do
    while IFS= read -r name; do
        if rrpk_uninstall_package "$name"; then owners["$name"]=1; fi
    done < <(sed -n 's/^Package:[[:space:]]*\([^[:space:]]*\)[[:space:]]*$/\1/p' "$file")
done < <(find src -type f -path '*/debian/control' -print 2>/dev/null)

# Guard against APT cascading into unrelated packages, including every
# optional Recommends/Suggests choice in menuconfig. Those packages are
# installed by their own opt-in flow, NOT owned by rrpk. APT remove does not
# imply autoremove, but dependency conflicts can still expand a transaction.
# Fail rather than silently uninstalling a user's SDK, utility or other app.
rrpk_uninstall_verify_plan() {
    local operation=$1 simulation package raw name
    shift
    simulation=$(LC_ALL=C apt-get --simulate "$operation" -- "$@") || {
        echo "Could not safely simulate the RustyRig $operation transaction." >&2
        return 2
    }
    local -a extra=()
    while IFS= read -r raw; do
        [[ $raw == Remv\ * || $raw == Purg\ * ]] || continue
        package=${raw#* }
        name=${package%% *}
        if ! rrpk_uninstall_package "$name"; then
            extra+=("$name")
        fi
    done <<< "$simulation"
    if (("${#extra[@]}")); then
        echo "REFUSING $operation: APT would also remove packages not owned by rrpk:" >&2
        printf '  %s\n' "${extra[@]}" >&2
        echo 'Optional menuconfig packages (libnotify, tools, SDKs, data) must remain installed.' >&2
        echo 'Resolve the dependency conflict manually; uninstall did not proceed.' >&2
        return 2
    fi
    # APT may still propose auto-removable dependencies; it does not remove
    # them unless a separate autoremove action is run (which rrpk never does).
    return 0
}
rrpk_debconf_leftovers() {
    local name result
    command -v debconf-show >/dev/null 2>&1 || return 0
    for name in "${!owners[@]}"; do
        if ((EUID == 0)); then
            result=$(debconf-show "$name" 2>/dev/null || :)
        else
            result=$(sudo -n debconf-show "$name" 2>/dev/null || :)
        fi
        [[ -n $result ]] && printf '%s\n' "$name"
    done | LC_ALL=C sort -u
}
rrpk_debconf_purge() {
    local name result
    local -a pending=()
    mapfile -t pending < <(rrpk_debconf_leftovers)
    (("${#pending[@]}")) || {
        echo 'No leftover RustyRig debconf answers found.'
        return 0
    }
    echo 'RustyRig debconf owners with residual answers:'
    printf '  %s\n' "${pending[@]}"
    if ! command -v debconf-communicate >/dev/null 2>&1; then
        echo 'debconf-communicate is required to clean these residual answers.' >&2
        return 1
    fi
    for name in "${pending[@]}"; do
        if ((EUID == 0)); then
            result=$(printf 'PURGE\n' | debconf-communicate "$name") || return 1
        else
            result=$(printf 'PURGE\n' | sudo debconf-communicate "$name") || return 1
        fi
        case "$result" in 0*) ;; *)
            printf 'Failed debconf purge for %s: %s\n' "$name" "$result" >&2
            return 1 ;;
        esac
    done
    echo 'Debconf cleanup complete.'
}
if (("${#installed[@]}" == 0)); then
    echo 'No installed RustyRig packages need removal.'
else
    if [[ $purging == 1 ]]; then
        echo 'APT will purge these RustyRig packages and dpkg conffiles:'
    else
        echo 'APT will remove these RustyRig packages and keep configuration:'
    fi
    printf '  %s\n' "${installed[@]}"
    echo 'User home directories and station databases are outside this operation.'
    operation=remove
    [[ $purging == 1 ]] && operation=purge
    RRPK_REPORT_STAGE='removing RustyRig packages'
    rrpk_uninstall_verify_plan "$operation" "${installed[@]}" || exit $?
    echo 'Optional Recommends/Suggests and their SDKs/tools will be kept installed.'
    # No -y: APT shows the dependency plan and asks for consent.
    if ((EUID == 0)); then
        apt-get "$operation" -- "${installed[@]}"
    else
        sudo apt-get "$operation" -- "${installed[@]}"
    fi
    remaining=()
    for package in "${installed[@]}"; do
        status=$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || :)
        case "$status" in
            ''|not-installed) ;;
            config-files) [[ $purging == 1 ]] && remaining+=("$package") ;;
            *) remaining+=("$package") ;;
        esac
    done
    if (("${#remaining[@]}")); then
        printf 'Package removal incomplete:\n' >&2
        printf '  %s\n' "${remaining[@]}" >&2
        exit 1
    fi
fi
if [[ $purging == 1 ]]; then
    # Explicit --purge or 'toolkit purge' authorizes debconf cleanup too.
    rrpk_debconf_purge
else
    residual_packages=()
    while IFS=$'\t' read -r package status; do
        [[ $status == config-files ]] || continue
        rrpk_uninstall_package "$package" && residual_packages+=("$package")
    done < <(dpkg-query -W -f='${binary:Package}\t${db:Status-Status}\n')
    if (("${#residual_packages[@]}")); then
        echo 'RustyRig packages retaining dpkg configuration:'
        printf '  %s\n' "${residual_packages[@]}"
    fi
    mapfile -t residual_answers < <(rrpk_debconf_leftovers)
    if (("${#residual_answers[@]}")); then
        echo 'RustyRig debconf answers remain for:'
        printf '  %s\n' "${residual_answers[@]}"
    fi
    if (("${#residual_packages[@]} + ${#residual_answers[@]}")); then
        echo 'Configuration has been preserved.'
        echo 'For a full cleanup later: ./toolkit uninstall --purge'
        if (: </dev/tty >/dev/tty) 2>/dev/null; then
            printf '%s\n' 'WARNING: Purging will permanently remove the listed RustyRig system configuration files and saved debconf answers.' 'Personal files and station databases are not targeted by this operation.' >/dev/tty
            printf 'Remove this remaining RustyRig configuration? [y/N] ' >/dev/tty
            IFS= read -r answer </dev/tty || answer=''
            case "$answer" in
                y|Y|yes|YES)
                    # This second, explicit approval is separate from the
                    # earlier apt remove confirmation.
                    if (("${#residual_packages[@]}")); then
                        rrpk_uninstall_verify_plan purge "${residual_packages[@]}" || exit $?
                        echo 'Purging residual dpkg configuration for:'
                        printf '  %s\n' "${residual_packages[@]}"
                        if ((EUID == 0)); then
                            apt-get purge -- "${residual_packages[@]}"
                        else
                            sudo apt-get purge -- "${residual_packages[@]}"
                        fi
                    fi
                    # APT can exit successfully after declining its plan.
                    # Never claim a complete purge while conffiles remain.
                    for package in "${residual_packages[@]}"; do
                        status=$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || :)
                        case "$status" in
                            ''|not-installed) ;;
                            *) echo "Configuration still remains for $package; aborting debconf purge." >&2
                               exit 1 ;;
                        esac
                    done
                    rrpk_debconf_purge
                    purging=1
                    ;;
                *) echo 'Keeping system configuration.' ;;
            esac
        fi
    fi
fi
rrpk_banner success "DEBIAN UNINSTALL COMPLETE" "APT operation: ${operation:-none}" "Configuration purge: $([[ $purging == 1 ]] && echo requested || echo not-requested)"
