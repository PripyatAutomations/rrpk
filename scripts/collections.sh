#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
. .modules
. .package-scope.sh
. scripts/source-refs.sh

usage() {
    cat <<'EOF'
Usage: ./toolkit collection list|status
       ./toolkit collection show NAME
       ./toolkit collection save NAME
       ./toolkit collection set NAME           # select active collection
       ./toolkit collection set NAME REPO branch|tag|commit REF
       ./toolkit collection set NAME REPO default
       ./toolkit collection use NAME [--with-testdata]
       ./toolkit collection delete NAME

Collections store per-repository refs; unspecified repos use their remote
default. save pins the current checked-out commits. set creates or edits
a local collection (copying a shipped collection if it exists).
The one-argument 'set NAME' selects the active collection, like 'use NAME'
and menuconfig. Editing an individual repository ref does not switch the
active collection.
EOF
}
action=${1:-help}
[[ $# == 0 ]] || shift
name=${1:-}
case "$action" in
    help|-h|--help) usage ;;
    list)
        [[ $# == 0 ]] || { usage >&2; exit 2; }
        for file in collections/*.refs .rrpk-collections/*.refs; do
            [[ -f $file ]] || continue
            name=${file##*/}; name=${name%.refs}
            # Local overrides appear once, and their source is visible.
            [[ $file != collections/* || ! -f .rrpk-collections/$name.refs ]] || continue
            printf '%-24s %s\n' "$name" "$file"
        done ;;
    status)
        [[ $# == 0 ]] || { usage >&2; exit 2; }
        printf '%-24s %-28s %s\n' Repository Reference Commit
        for module in $SOURCES $TESTDATA_BUILD; do
            dir="src/$module"
            if [[ ! -d $dir/.git && ! -f $dir/.git ]]; then
                printf '%-24s %s\n' "$module" '(not cloned)'
                continue
            fi
            sha=$(git -C "$dir" rev-parse --verify HEAD 2>/dev/null || :)
            ref=$(git -C "$dir" symbolic-ref --quiet --short HEAD || :)
            if [[ -z $ref ]]; then
                ref=$(git -C "$dir" describe --tags --exact-match HEAD 2>/dev/null || :)
                ref=${ref:+tag:$ref}
                ref=${ref:-detached}
            fi
            dirty=$(git -C "$dir" status --porcelain --ignore-submodules=none)
            [[ -z $dirty ]] || ref+=" (dirty)"
            printf '%-24s %-28s %s\n' "$module" "$ref" "${sha:0:12}"
        done ;;
    show)
        [[ $# == 1 ]] || { usage >&2; exit 2; }
        file=$(rrpk_collection_file "$name")
        declare -A kinds=() values=()
        rrpk_collection_load "$file"
        printf '# %s; unspecified repositories use their remote default\n' "$file"
        cat -- "$file" ;;
    use)
        [[ $# -ge 1 ]] && rrpk_collection_name_ok "$name" || { usage >&2; exit 2; }
        shift
        # Selecting a collection is also a persistent build preference.
        # Do not change saved settings when ref resolution or Git update
        # fails. Load and preserve all other menuconfig selections.
        bash scripts/fetch-all.sh --collection "$name" "$@" || exit $?
        rrpk_config_load || exit $?
        RRPK_CFG_COLLECTION=$name
        rrpk_config_save || exit $?
        printf 'Active build collection saved: %s\n' "$RRPK_CFG_COLLECTION"
        echo 'Next ./toolkit build uses this collection unless -c overrides it.' ;;
    save)
        [[ $# == 1 ]] && rrpk_collection_name_ok "$name" || { usage >&2; exit 2; }
        [[ ! -e .rrpk-collections/$name.refs && ! -e collections/$name.refs ]] ||
            { rrpk_ref_error "Collection $name already exists; choose a new name"; exit 1; }
        mkdir -p .rrpk-collections
        temp=$(mktemp .rrpk-collections/.save.XXXXXXXX)
        trap 'rm -f -- "$temp"' EXIT
        for module in $SOURCES $TESTDATA_BUILD; do
            dir="src/$module"
            if [[ ! -d $dir/.git && ! -f $dir/.git ]]; then
                [[ " $BUILD " != *" $module "* ]] ||
                    { rrpk_ref_error "Missing checkout: $module"; exit 1; }
                printf '%s default -\n' "$module" >> "$temp"
                continue
            fi
            dirty=$(git -C "$dir" status --porcelain --ignore-submodules=none)
            [[ -z $dirty ]] || { rrpk_ref_error "$module has uncommitted changes; snapshot would omit them"; exit 1; }
            if sha=$(git -C "$dir" rev-parse --verify HEAD 2>/dev/null); then
                printf '%s commit %s\n' "$module" "$sha" >> "$temp"
            elif [[ " $BUILD " != *" $module "* ]]; then
                printf '%s default -\n' "$module" >> "$temp"
            else
                rrpk_ref_error "$module has no commit"; exit 1
            fi
        done
        mv -- "$temp" ".rrpk-collections/$name.refs"
        printf 'Saved %s (exact commits for cloned repositories; absent optional repos use defaults).\n' "$name" ;;
    set)
        # Short form: 'collection set v1.2.1-pre' selects the default build
        # collection. The existing 3/4-argument form still edits refs.
        if [[ $# == 1 ]]; then
            rrpk_collection_name_ok "$name" || { usage >&2; exit 2; }
            exec bash scripts/collections.sh use "$name"
        fi
        [[ $# == 3 || $# == 4 ]] && rrpk_collection_name_ok "$name" || { usage >&2; exit 2; }
        module=$2; kind=$3; value=${4:--}
        rrpk_module_ok "$module" && rrpk_ref_ok "$kind" "$value" ||
            { rrpk_ref_error "Invalid repository/ref: $module $kind $value"; exit 2; }
        declare -A kinds=() values=()
        if [[ -f .rrpk-collections/$name.refs || -f collections/$name.refs ]]; then
            file=$(rrpk_collection_file "$name")
            rrpk_collection_load "$file"
        fi
        kinds[$module]=$kind; values[$module]=$value
        mkdir -p .rrpk-collections
        temp=$(mktemp .rrpk-collections/.set.XXXXXXXX)
        trap 'rm -f -- "$temp"' EXIT
        for module in $SOURCES $TESTDATA_BUILD; do
            [[ -v 'kinds[$module]' ]] || continue
            printf '%s %s %s\n' "$module" "${kinds[$module]}" "${values[$module]}" >> "$temp"
        done
        mv -- "$temp" ".rrpk-collections/$name.refs"
        echo "Updated local collection definition: $name"
        echo "Checkouts are unchanged; run ./toolkit update to apply the saved collection." ;;
    delete)
        [[ $# == 1 ]] && rrpk_collection_name_ok "$name" || { usage >&2; exit 2; }
        [[ -f .rrpk-collections/$name.refs ]] ||
            { rrpk_ref_error "No local collection $name (shipped collections cannot be deleted here)"; exit 1; }
        rrpk_config_load || exit $?
        if [[ $RRPK_CFG_COLLECTION == "$name" ]]; then
            echo "Cannot delete active collection $name. Select another with ./toolkit collection use NAME first." >&2
            exit 2
        fi
        rm -- ".rrpk-collections/$name.refs"
        echo "Deleted local collection: $name" ;;
    *) usage >&2; exit 2 ;;
esac
