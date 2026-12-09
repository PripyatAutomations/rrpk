#!/usr/bin/env bash
# Conservative dependency layers, audited against source Build-Depends.
# A layer is an installation barrier, not a runtime dependency declaration.
rrpk_schedule_wave() {
    case "$1" in
        librustyaxe) echo 0 ;;
        librrprotocol|callsign-lookup) echo 1 ;;
        librustyrig) echo 2 ;;
        rustyrig-rrserver|rustyrig-client|rustyrig-rrbridge|rustyrig-modems|rustyrig-modems-gpl3|rustyrig-testdata) echo 3 ;;
        *) echo "No build dependency schedule for $1" >&2; return 1 ;;
    esac
}
rrpk_schedule_dependencies() {
    case "$1" in
        librustyaxe|rustyrig-modems-gpl3|rustyrig-testdata) ;;
        librrprotocol|callsign-lookup) echo librustyaxe ;;
        librustyrig) echo librustyaxe librrprotocol ;;
        rustyrig-rrserver|rustyrig-client|rustyrig-rrbridge|rustyrig-modems) echo librustyaxe librrprotocol librustyrig ;;
        *) return 1 ;;
    esac
}
rrpk_schedule_validate() {
    local module dep wave depwave
    local -A selected=()
    for module in "$@"; do
        [[ -z ${selected[$module]+x} ]] || { echo "Duplicate module: $module" >&2; return 1; }
        selected[$module]=1
        rrpk_schedule_wave "$module" >/dev/null || return
    done
    for module in "$@"; do
        wave=$(rrpk_schedule_wave "$module") || return
        for dep in $(rrpk_schedule_dependencies "$module"); do
            [[ -n ${selected[$dep]+x} ]] || { echo "Missing dependency: $module -> $dep" >&2; return 1; }
            depwave=$(rrpk_schedule_wave "$dep") || return
            ((depwave < wave)) || { echo "Invalid dependency layer: $module -> $dep" >&2; return 1; }
        done
    done
}
