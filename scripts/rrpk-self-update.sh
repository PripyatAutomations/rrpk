#!/usr/bin/env bash
# Update rrpk itself only. Never fetch, clone, switch or build source repos.
# Return 75 if executable toolkit inputs changed; the caller must restart.
# Source this file then call rrpk_update_toolkit.
rrpk_update_toolkit() {
    local root old_head new_head branch
    root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd) || return
    branch=$(git -C "$root" branch --show-current) || return
    if [[ $branch != master ]]; then
        printf 'rrpk update requires master (currently: %s).\n' "${branch:-detached HEAD}" >&2
        printf 'Switch with: git -C %q switch master\n' "$root" >&2
        return 2
    fi
    old_head=$(git -C "$root" rev-parse --verify HEAD) || return
    printf '[UPDATE  ] Checking rrpk/master (no source checkout changes)\n'
    git -C "$root" pull --ff-only || return
    new_head=$(git -C "$root" rev-parse --verify HEAD) || return
    if rrpk_update_requires_restart "$old_head" "$new_head"; then
        # Never continue executing toolkit code after it has been replaced.
        # Highlight the restart requirement on a terminal, but keep logs
        # readable without ANSI escapes and honor NO_COLOR.
        local yellow='' reset=''
        if [[ -t 2 && -z ${NO_COLOR:-} && ${TERM:-dumb} != dumb ]]; then
            yellow=
    return 0
}
\033[1;33m'
            reset=
    return 0
}
\033[0m'
        fi
        printf '\n%s' "$yellow" >&2
        printf '======================================================================\n' >&2
        printf '  WARNING: RRPK TOOLKIT UPDATED - RESTART REQUIRED\n' >&2
        printf '======================================================================\n' >&2
        printf '  Toolkit files changed:\n' >&2
        printf '    %s -> %s\n' "$old_head" "$new_head" >&2
        printf '  Rerun the same ./toolkit command to load the updated scripts.\n' >&2
        printf '======================================================================%s\n\n' "$reset" >&2
        return 75
    fi
    return 0
}
