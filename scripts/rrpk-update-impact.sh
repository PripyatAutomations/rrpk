#!/usr/bin/env bash
# Only executable/toolkit inputs require restarting the currently running
# toolkit after an rrpk fast-forward. Documentation and CI workflows do not.
# Unknown file types fail safe: treat them as possible toolkit inputs.
rrpk_update_requires_restart() {
    local previous=$1 current=$2 status
    [[ $previous != "$current" ]] || return 1
    if git diff --quiet "$previous" "$current" -- . \
        ':(exclude).github/workflows/**' \
        ':(exclude)doc/**' \
        ':(exclude)docs/**' \
        ':(exclude,glob)**/*.md' \
        ':(exclude,glob)**/*.txt' \
        ':(exclude,glob)**/*.rst' \
        ':(exclude,glob)**/*.adoc' \
        ':(exclude)README' \
        ':(exclude)LICENSE' \
        ':(exclude)LICENSE-*' \
        ':(exclude)COPYING' \
        ':(exclude)COPYING-*' \
        ':(exclude)CHANGELOG' \
        ':(exclude)CHANGELOG-*' \
        ':(exclude)NEEDS-TESTING'; then
        return 1
    else
        status=$?
    fi
    if (( status != 1 )); then
        printf 'Unable to inspect rrpk update (%s -> %s); restarting safely.\n' "$previous" "$current" >&2
    fi
    return 0
}
