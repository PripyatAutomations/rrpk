#!/usr/bin/env bash
# Source collection names and ref manifest parsing. Data only; no checkout. 
rrpk_ref_error() { printf 'rrpk refs: %s\n' "$*" >&2; return 1; }

rrpk_collection_name_ok() {
    [[ $1 =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ && $1 != . && $1 != .. ]]
}

rrpk_module_ok() {
    [[ $1 != rustyrig-fw && " $SOURCES $TESTDATA_BUILD " == *" $1 "* && -n $1 && $1 != *[[:space:]]* ]]
}

rrpk_ref_ok() {
    local kind=$1 value=$2
    case "$kind" in
        default) [[ $value == - ]] ;;
        branch) [[ $value != -* && $value != HEAD ]] &&
            git check-ref-format "refs/heads/$value" >/dev/null ;;
        tag) [[ $value != -* ]] && git check-ref-format "refs/tags/$value" >/dev/null ;;
        commit) [[ $value =~ ^[0-9a-fA-F]{40}$ ]] ;;
        *) return 1 ;;
    esac
}

rrpk_collection_file() {
    rrpk_collection_name_ok "$1" || { rrpk_ref_error "Invalid collection name: $1"; return 1; }
    local selected=$1
    # The built-in dev alias must never be shadowed by an older local
    # collection that pins a stale test build or retired staging branch.
    if [[ $selected == dev ]]; then
        [[ -f collections/dev.refs ]] || { rrpk_ref_error "Missing built-in dev collection"; return 1; }
        printf '%s\n' collections/dev.refs
        return 0
    fi
    # Resolve aliases at the shared lookup layer for every command.
    case "$selected" in
        daily|release)
            selected=$(bash scripts/select-published.sh "$selected") || return ;;
        *)
            # Version-only collection names are canonical; old release-v*
            # manifests remain readable as historical snapshots.
            if [[ ! -f ".rrpk-collections/$selected.refs" && ! -f "collections/$selected.refs" ]] &&
               [[ $selected =~ ^[0-9]{8}\.[0-9]{2}-daily$ ||
                  $selected =~ ^(release-)?v[0-9]+\.[0-9]+\.[0-9]+(-rc[0-9]+)?$ ]]; then
                selected=$(bash scripts/select-published.sh "$selected") || return
            fi ;;
    esac
    if [[ -f ".rrpk-collections/$selected.refs" ]]; then
        printf '%s\n' ".rrpk-collections/$selected.refs"
    elif [[ -f "collections/$selected.refs" ]]; then
        printf '%s\n' "collections/$selected.refs"
    else
        rrpk_ref_error "Unknown collection: $1"
    fi
}

rrpk_collection_load() {
    local file=$1 module kind value extra
    while read -r module kind value extra; do
        [[ -n $module && $module != \#* ]] || continue
        if ! rrpk_module_ok "$module" || ! rrpk_ref_ok "$kind" "$value" ||
           [[ -n $extra || -v 'kinds[$module]' ]]; then
            rrpk_ref_error "Invalid or duplicate collection entry in $file: $module $kind $value $extra"
            return 1
        fi
        kinds[$module]=$kind
        values[$module]=$value
    done < "$file"
}

