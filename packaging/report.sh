#!/usr/bin/env bash
# Shared terminal reporting. No ANSI sequences in redirected output.
rrpk_banner() {
    local kind=$1 title=$2 color='' reset='' code fd=1
    shift 2
    case "$kind" in
        success) code=32 ;;
        restart) code=33; fd=2 ;;
        *) code=31; fd=2 ;;
    esac
    if [[ -t $fd && ${TERM:-dumb} != dumb && -z ${NO_COLOR+x} ]]; then
        color=$(printf '\033[1;%sm' "$code")
        reset=$(printf '\033[0m')
    fi
    {
        printf '\n%s%s%s\n' "$color" '============================================================' "$reset"
        printf '%s  %s%s\n' "$color" "$title" "$reset"
        printf '%s%s%s\n\n' "$color" '============================================================' "$reset"
        if (($#)); then printf '    %s\n' "$@"; fi
        printf '\n%s%s%s\n\n' "$color" '============================================================' "$reset"
    } >&"$fd"
}

rrpk_report_exit() {
    local status=$1
    if ((status == 0 || status == 75)); then
        return 0
    fi
    rrpk_banner failure "!!! ${RRPK_REPORT_ACTION:-BUILD} STOPPED !!!" \
        "Stage: ${RRPK_REPORT_STAGE:-initialization}" \
        "Exit status: $status" \
        "See the diagnostics immediately above for the cause."
}

rrpk_report_begin() {
    RRPK_REPORT_ACTION=$1
    RRPK_REPORT_STAGE=initialization
    trap 'rrpk_report_exit "$?"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
}

# Arguments are the current invocation's package paths, not a directory scan.
rrpk_package_summary() {
    local file name version arch section metadata key value
    local -a rows=()
    for file in "$@"; do
        metadata=$(dpkg-deb -f "$file" Package Version Architecture Section) || return
        name='' version='' arch='' section=''
        while IFS=':' read -r key value; do
            value=${value# }
            case "$key" in
                Package) name=$value ;;
                Version) version=$value ;;
                Architecture) arch=$value ;;
                Section) section=$value ;;
            esac
        done <<< "$metadata"
        [[ -n $name && -n $version && -n $arch ]] || return 1
        case "$name" in
            *-dbgsym) section=debug ;;
            *-dev) section=development ;;
            *) section=${section:-other} ;;
        esac
        rows+=("$(printf '%-18s %-34s %-10s %s' "$section" "$name" "$arch" "$version")")
    done
    if ((${#rows[@]})); then
        printf '    %-18s %-34s %-10s %s\n' Category Package Arch Version
        printf '%s\n' "${rows[@]}" | LC_ALL=C sort | sed 's/^/    /'
    fi
}

# Compact, stable progress lines. Keep compiler/APT output untouched.
rrpk_note() {
    local kind=$1 label=$2 color='' reset='' code=36
    shift 2
    case "$kind" in
        ok) code=32 ;;
        warn) code=33 ;;
        error) code=31 ;;
        step) code=36 ;;
    esac
    if [[ -t 1 && ${TERM:-dumb} != dumb && -z ${NO_COLOR+x} ]]; then
        color=$(printf '\033[1;%sm' "$code")
        reset=$(printf '\033[0m')
    fi
    printf '%s[%-8s]%s %s\n' "$color" "$label" "$reset" "$*"
}

rrpk_duration() {
    local seconds=$1
    printf '%02d:%02d:%02d' "$((seconds / 3600))" "$((seconds / 60 % 60))" "$((seconds % 60))"
}

# Authenticate before timing or modifying any build artifacts. Root builds
# (including CI containers without sudo) need no authentication.
rrpk_build_authenticate() {
    if (( EUID != 0 )); then
        RRPK_REPORT_STAGE="sudo authentication"
        rrpk_note step AUTH "Validating sudo credentials before starting build timer"
        sudo -v || return
    fi
}
