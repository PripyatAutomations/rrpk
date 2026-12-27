#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
. packaging/build-schedule.sh
. packaging/report.sh
. .modules
rrpk_schedule_validate $SOURCES $TESTDATA_BUILD
if rrpk_schedule_validate librustyaxe rustyrig-client; then
    echo 'FAIL: missing dependency accepted' >&2
    exit 1
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
status=0
start=$SECONDS
bash -s "$work" <<'INNER' || status=$?
set -euo pipefail
. packaging/build-schedule.sh
. packaging/report.sh
run_logs=$1
status_dir=$1
wave_pids=()
declare -A rrpk_pid_module=()
trap 'rc=$?; for pid in "${wave_pids[@]}"; do kill -TERM -- "-$pid" 2>/dev/null || :; done; for pid in "${wave_pids[@]}"; do wait "$pid" 2>/dev/null || :; done; exit "$rc"' EXIT
set -m
for x in slow fail; do
    (
        set +m
        trap - EXIT INT TERM
        trap 'rc=$?; printf "%s\n" "$rc" > "$status_dir/$BASHPID.tmp"; mv "$status_dir/$BASHPID.tmp" "$status_dir/$BASHPID"; exit "$rc"' EXIT
        if [[ $x == slow ]]; then
            sleep 20
            touch "$status_dir/slow-finished"
        else
            sleep 0.2
            exit 42
        fi
    ) &
    wave_pids+=("$!")
    rrpk_pid_module[$!]=$x
done
rrpk_wait_batch "$status_dir" "${wave_pids[@]}"
INNER
[[ $status == 42 && $((SECONDS-start)) -lt 5 && ! -e $work/slow-finished ]]
echo 'PASS: dependency validation and fail-fast sibling cancellation'
