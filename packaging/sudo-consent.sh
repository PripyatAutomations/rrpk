#!/usr/bin/env bash
# Explicit consent boundary for rrpk commands needing package-manager root.
# Source from toolkit; does not authorize privileged operations on its own.
rrpk_sudo_consent() {
    local operation=${1:-package management} answer
    (( EUID != 0 )) || return 0
    if ! command -v sudo >/dev/null 2>&1; then
        printf 'rrpk: %s needs administrator access, but sudo is not installed.\n' "$operation" >&2
        echo 'Install sudo (or run the operation explicitly as root). No packages were changed.' >&2
        return 2
    fi
    if ! (: </dev/tty >/dev/tty) 2>/dev/null; then
        echo "rrpk: $operation needs sudo, but no interactive terminal is available." >&2
        echo 'Refusing unattended sudo; run the command directly in a terminal.' >&2
        return 2
    fi
    printf 'rrpk: Allow sudo for %s? No additional packages will be removed without the APT plan. [y/N] ' "$operation" >/dev/tty
    read -r answer </dev/tty || return 2
    case "$answer" in
        y|Y|yes|YES) ;;
        *) echo 'rrpk: sudo not authorized; no operation started.' >&2; return 2 ;;
    esac
    sudo -v </dev/tty
}
