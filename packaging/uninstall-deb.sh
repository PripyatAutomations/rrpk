#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
. .package-scope.sh
. packaging/report.sh
rrpk_report_begin 'DEBIAN UNINSTALL'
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
    rrpk_banner success "NOTHING TO UNINSTALL" "No selected $RRPK_SCOPE packages installed."
    exit 0
fi
printf 'Removing selected %s packages:\n' "$RRPK_SCOPE"
printf '  %s\n' "${installed[@]}"
echo 'Configuration and user data will not be purged.'
# Leave APT's interactive confirmation enabled so the operator can inspect
# reverse dependencies (including other applications using these SDKs).
RRPK_REPORT_STAGE="removing selected packages"
if ((EUID == 0)); then
    apt-get remove -- "${installed[@]}"
else
    sudo apt-get remove -- "${installed[@]}"
fi
# APT may exit successfully when the user declines. Verify actual removal.
remaining=()
for package in "${installed[@]}"; do
    status=$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || :)
    case "$status" in
        ''|not-installed|config-files) ;;
        *) remaining+=("$package") ;;
    esac
done
if ((${#remaining[@]})); then
    rrpk_banner warning "UNINSTALL INCOMPLETE" "${#remaining[@]} selected packages remain installed."
    exit 1
fi
rrpk_banner success "DEBIAN UNINSTALL COMPLETE" "Packages removed: ${#installed[@]}" "Scope: $RRPK_SCOPE"
