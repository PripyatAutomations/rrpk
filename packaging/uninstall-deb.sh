#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
. .package-scope.sh
. packaging/report.sh
purging=${RRPK_PURGE:-0}
if [[ $purging == 1 ]]; then
    rrpk_report_begin 'DEBIAN PURGE'
else
    rrpk_report_begin 'DEBIAN UNINSTALL'
fi
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

# Match installed package names, not files in deb/ (which may be missing
# or from a different collection). Include development and debug packages.
# Scoped removal retains shared dependencies for the other application.
installed=()
RRPK_REPORT_STAGE="discovering installed packages"
inventory=$(dpkg-query -W -f='${binary:Package}\t${db:Status-Status}\n')
while IFS=$'\t' read -r package status; do
    case "$status" in
        installed|unpacked|half-configured|half-installed|triggers-awaited|triggers-pending) ;;
        config-files) [[ $purging == 1 ]] || continue ;;
        *) continue ;;
    esac
    name=${package%%:*}
    case "$name" in
        rustyrig-server|rustyrig-server-*)
            [[ $RRPK_SCOPE != client ]] || continue ;;
        rustyrig-client|rustyrig-client-*|gmatrix|gmatrix-dbgsym)
            [[ $RRPK_SCOPE != server ]] || continue ;;
        rustyrig-*|librustyaxe*|librustyrig*|librustyui*|librustyirc*|librustyscript*|librrprotocol*|libfwdspmgr*)
            [[ $RRPK_SCOPE == all ]] || continue ;;
        *) continue ;;
    esac
    installed+=("$package")
done <<< "$inventory"

if ((${#installed[@]} == 0)); then
    rrpk_banner success "NOTHING TO REMOVE" "No selected $RRPK_SCOPE packages installed or awaiting purge."
    exit 0
fi
if [[ $purging == 1 ]]; then
    printf 'Purging selected %s packages (including dpkg conffiles):\n' "$RRPK_SCOPE"
    echo 'Personal configuration and databases under user home directories are NOT deleted.'
else
    printf 'Removing selected %s packages:\n' "$RRPK_SCOPE"
    echo 'Configuration and user data will not be purged.'
fi
printf '  %s\n' "${installed[@]}"
# Leave APT's interactive confirmation enabled so the operator can inspect
# reverse dependencies (including other applications using these SDKs).
RRPK_REPORT_STAGE="removing selected packages"
operation=remove
[[ $purging == 1 ]] && operation=purge
# A scoped uninstall must not silently expand to other packages, especially
# optional third-party utilities and SDKs from a user's earlier install.
# APT still presents and confirms the actual transaction interactively.
rrpk_uninstall_verify_plan() {
    local operation=$1 simulation raw name package
    shift
    local -A requested=()
    for package in "$@"; do
        requested["${package%%:*}"]=1
    done
    simulation=$(LC_ALL=C apt-get --simulate "$operation" -- "$@") || {
        echo "Could not safely simulate the RustyRig $operation transaction." >&2
        return 2
    }
    local -a extra=()
    while IFS= read -r raw; do
        [[ $raw == Remv\ * || $raw == Purg\ * ]] || continue
        package=${raw#* }
        name=${package%% *}
        if [[ -z ${requested["${name%%:*}"]+selected} ]]; then
            extra+=("$name")
        fi
    done <<< "$simulation"
    if (( ${#extra[@]} )); then
        echo "REFUSING $operation: APT would also remove packages outside the selected scope:" >&2
        printf '  %s\n' "${extra[@]}" >&2
        echo 'Resolve the dependency conflict manually; uninstall did not proceed.' >&2
        return 2
    fi
}
rrpk_uninstall_verify_plan "$operation" "${installed[@]}" || exit $?
echo 'Optional Recommends/Suggests and their SDKs/tools will be kept installed.'
if ((EUID == 0)); then
    apt-get "$operation" -- "${installed[@]}"
else
    sudo apt-get "$operation" -- "${installed[@]}"
fi
# APT may exit successfully when the user declines. Verify actual removal.
remaining=()
for package in "${installed[@]}"; do
    status=$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || :)
    case "$status" in
        ''|not-installed) ;;
        config-files) [[ $purging == 1 ]] && remaining+=("$package") ;;
        *) remaining+=("$package") ;;
    esac
done
if ((${#remaining[@]})); then
    rrpk_banner warning "PACKAGE REMOVAL INCOMPLETE" "${#remaining[@]} selected packages remain installed or unpurged."
    exit 1
fi
rrpk_banner success "DEBIAN ${operation^^} COMPLETE" "Packages processed: ${#installed[@]}" "Scope: $RRPK_SCOPE"
