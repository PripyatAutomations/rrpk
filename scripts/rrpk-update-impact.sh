#!/usr/bin/env bash
# Decide whether a fast-forward of rrpk changed executable build/toolkit input.
# GitHub Actions workflows are CI orchestration, not local build inputs.
# Return 0 when the caller must restart, 1 for workflow-only/no-op changes.
rrpk_update_requires_restart() {
    local previous=$1 current=$2 status
    [[ $previous != "$current" ]] || return 1
    if git diff --quiet "$previous" "$current" -- . ':(exclude).github/workflows/**'; then
        return 1
    else
        status=$?
    fi
    if (( status != 1 )); then
        printf 'Unable to inspect rrpk update (%s -> %s); restarting safely.\n' "$previous" "$current" >&2
    fi
    return 0
}
