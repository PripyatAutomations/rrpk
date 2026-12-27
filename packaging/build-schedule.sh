#!/usr/bin/env bash
# Conservative dependency layers, audited against source Build-Depends.
# A layer is an installation barrier, not a runtime dependency declaration.
rrpk_schedule_wave() {
    case "$1" in
        librustyaxe) echo 0 ;;
        librrprotocol|callsign-lookup) echo 1 ;;
        librustyrig-patchbay)
            # Catalog and core packages need only librustyaxe. Executable
            # audio/DSP modules need librustyrig's installed processor SDK.
            case "${RRPK_PACKAGE_BINARY:-}" in
                core|dev|logic|routing|timers) echo 1 ;;
                *) echo 3 ;;
            esac ;;
        librustyrig) echo 2 ;;
        rustyrig-rrserver|rustyrig-client|rustyrig-rrbridge|rustyrig-modems|rustyrig-modems-gpl3|rustyrig-testdata) echo 3 ;;
        *) echo "No build dependency schedule for $1" >&2; return 1 ;;
    esac
}
rrpk_schedule_dependencies() {
    case "$1" in
        librustyaxe|rustyrig-modems-gpl3|rustyrig-testdata) ;;
        librrprotocol|callsign-lookup) echo librustyaxe ;;
        librustyrig-patchbay)
            case "${RRPK_PACKAGE_BINARY:-}" in
                core|dev|logic|routing|timers) echo librustyaxe ;;
                *) echo librustyaxe librrprotocol librustyrig ;;
            esac ;;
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

# Every worker writes its status to a private file before exiting. This
# avoids wait -n losing a job which finished before wait was entered.
rrpk_wait_batch() {
    local status_dir=$1 pid status module pending
    shift
    local -A active=()
    for pid in "$@"; do active[$pid]=1; done
    while ((${#active[@]})); do
        pending=0
        for pid in "${!active[@]}"; do
            if [[ -f $status_dir/$pid ]]; then
                read -r status < "$status_dir/$pid"
                wait "$pid" || :
                unset 'active[$pid]'
                wave_pids=("${!active[@]}")
                module=${rrpk_pid_module[$pid]}
                if ((status)); then
                    RRPK_REPORT_STAGE="building $module"
                    rrpk_note warn FAILED "$module (exit $status); $run_logs/$module.log"
                    rrpk_note warn STOP "Cancelling ${#wave_pids[@]} other active builds"
                    return "$status"
                fi
                rrpk_note ok BUILT "$module (full log: $run_logs/$module.log)"
            elif ! kill -0 "$pid" 2>/dev/null; then
                status=0
                wait "$pid" || status=$?
                unset 'active[$pid]'
                wave_pids=("${!active[@]}")
                RRPK_REPORT_STAGE="building ${rrpk_pid_module[$pid]}"
                if ((status == 0)); then status=1; fi
                return "$status"
            else
                pending=1
            fi
        done
        if ((pending && ${#active[@]})); then sleep 0.1; fi
    done
}
