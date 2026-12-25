#!/usr/bin/env bash
# Source selection for rrpk. Collections are data, never shell code.
# Caller has changed directory to rrpk root and sourced .modules/.package-scope.sh.
rrpk_ref_error() { printf 'rrpk refs: %s\n' "$*" >&2; return 1; }

rrpk_collection_name_ok() {
    [[ $1 =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ && $1 != . && $1 != .. ]]
}

rrpk_module_ok() {
    [[ " $SOURCES $TESTDATA_BUILD " == *" $1 "* && -n $1 && $1 != *[[:space:]]* ]]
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
    # Resolve aliases at the shared lookup layer for every command.
    case "$selected" in
        daily|release)
            selected=$(bash scripts/select-published.sh "$selected") || return ;;
        *)
            if [[ ! -f ".rrpk-collections/$selected.refs" && ! -f "collections/$selected.refs" ]] &&
               [[ $selected =~ ^[0-9]{8}\.[0-9]{2}-daily$ || $selected =~ ^release-v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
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

rrpk_clone_source() {
    local module=$1 dir="src/$1"
    if [[ -d "$dir/.git" || -f "$dir/.git" ]]; then
        return 0
    fi
    [[ ! -e $dir ]] || { rrpk_ref_error "Refusing to replace non-Git directory: $dir"; return 1; }
    git clone --depth=1 "https://github.com/PripyatAutomations/$module" "$dir"
}

# Keep generated build products out of status even on old branches/tags whose
# tracked .gitignore predates a packaging change. Preserve user exclusions,
# never hide tracked modifications, and never delete generated files.
rrpk_debian_excludes() {
    local dir=$1 exclude pattern package
    local -a patterns=(
        '/.pc/' '/debian/.debhelper/' '/debian/debhelper-build-stamp'
        '/debian/files' '/debian/files.new' '/debian/*.substvars'
        '/debian/*.substvars.new' '/debian/*.log' '/debian/*.debhelper'
        '/debian/*.debhelper.*' '/debian/tmp/' '/debian/tmp-*/'
        '/debian/*-dbgsym/' '/debian/autoreconf.before' '/debian/autoreconf.after'
        '*.deb' '*.udeb' '*.ddeb' '*.buildinfo' '*.changes' '/*.build'
    )
    # Include legacy staging names from before the source-package split.
    # These are directories only, never *.install or maintainer scripts.
    patterns+=(
        '/debian/rustyrig-*/' '/debian/libfwdspmgr/' '/debian/libfwdspmgr-dev/'
        '/debian/librustyaxe/' '/debian/librustyaxe1/' '/debian/librustyaxe-dev/'
        '/debian/librustyaxe-alsa/' '/debian/librustyaxe-pulseaudio/'
        '/debian/librustyirc1/' '/debian/librustyirc-dev/'
        '/debian/librustyscript1/' '/debian/librustyscript-dev/'
        '/debian/librustyui1/' '/debian/librustyui-dev/'
        '/debian/librustyui-gtk1/' '/debian/librustyui-gtk-dev/'
        '/debian/librustyui-curses1/' '/debian/librustyui-curses-dev/'
        '/debian/librrprotocol/' '/debian/librrprotocol1/' '/debian/librrprotocol-dev/'
        '/debian/librustyrig1/' '/debian/librustyrig-dev/' '/debian/gmatrix/'
        '/debian/rustyrig-server.rrserver.init'
    )
    # Shared FWDSP executable and libraries can survive a checkout of an
    # older revision that did not yet own or ignore these outputs.
    if [[ $(basename -- "$dir") == librustyrig ]]; then
        patterns+=('/fwdsp-worker' '/fwdsp/fwdsp' '/build/'
                  '/libfwdspmgr.so' '/libfwdspmgr.so.*'
                  '/librustyrig.so' '/librustyrig.so.*'
                  '/midi/rrmidi-monitor' '/midi/rrmidi-monitor.exe'
                  '/midi/rrmidi-alsa.so' '/midi/rrmidi-winmm.dll'
                  '/midi/rrmidi-coremidi.dylib')
    fi
    # Font fetch/extraction outputs can predate their tracked ignore rules.
    # Preserve source licenses and scripts under packaging/fonts itself.
    if [[ $(basename -- "$dir") == rustyrig-client ]]; then
        patterns+=('/packaging/fonts/cache/' '/packaging/fonts/prepared/')
    fi
    if [[ -f "$dir/debian/control" ]]; then
        while IFS= read -r package; do
            [[ $package =~ ^[a-z0-9][a-z0-9+.-]+$ ]] || continue
            patterns+=("/debian/$package/")
        done < <(sed -n 's/^Package:[[:space:]]*\([^[:space:]]*\)[[:space:]]*$/\1/p' "$dir/debian/control")
    fi
    exclude=$(git -C "$dir" rev-parse --path-format=absolute --git-path info/exclude) || return
    mkdir -p -- "$(dirname -- "$exclude")" || return
    touch -- "$exclude" || return
    local -a missing=()
    for pattern in "${patterns[@]}"; do
        if ! grep -Fxq -- "$pattern" "$exclude"; then
            missing+=("$pattern")
        fi
    done
    if ((${#missing[@]})); then
        printf '\n# rrpk: generated build artifacts\n' >> "$exclude" || return
        printf '%s\n' "${missing[@]}" >> "$exclude" || return
    fi
}

# Only repair untracked paths. Never stash, delete, or reset source edits.
# Inspect destination ignore rules in a disposable Git tree.
rrpk_source_preflight() (
    local dir=$1 sha=$2 dirty scratch entry path mode description exclude reason destination
    local -a blocked=()
    dirty=$(git -C "$dir" status --porcelain --untracked-files=all --ignore-submodules=none) || return
    [[ -n $dirty ]] || return 0
    scratch=$(mktemp -d) || return
    trap 'rm -rf -- "$scratch"' EXIT
    git init -q --template= "$scratch/ignore" || return
    git -C "$dir" ls-tree -r -z "$sha" > "$scratch/tree" || return
    while IFS= read -r -d '' entry; do
        path=${entry#*$'\t'}
        mode=${entry%% *}
        case "$path" in
            .gitignore|*/.gitignore)
                [[ $mode == 100644 || $mode == 100755 ]] || continue
                mkdir -p -- "$scratch/ignore/$(dirname -- "$path")" || return
                git -C "$dir" show "$sha:$path" > "$scratch/ignore/$path" || return ;;
        esac
    done < "$scratch/tree"
    exclude=$(git -C "$dir" rev-parse --path-format=absolute --git-path info/exclude) || return
    while IFS= read -r entry; do
        reason=''
        path=${entry:3}
        # Only auto-repair literal paths that cannot become ignore wildcards.
        if [[ ${entry:0:3} == '?? ' && $path =~ ^[a-zA-Z0-9_./+-]+$ ]]; then
            destination=$(git -C "$dir" ls-tree "$sha" -- "$path") || return
            if [[ -z $destination ]]; then
                if git -C "$scratch/ignore" -c core.excludesFile=/dev/null check-ignore -q -- "$path"; then
                    reason='already ignored by destination revision'
                elif [[ -f "$dir/$path" && ! -L "$dir/$path" ]] && command -v file >/dev/null 2>&1; then
                    description=$(LC_ALL=C file -b -- "$dir/$path") || return
                    case "$description" in
                        ELF*executable*|ELF*"shared object"*|ELF*relocatable*|PE32*executable*|Mach-O*executable*|Mach-O*"dynamically linked shared library"*|Mach-O*object*)
                            reason='recognized compiled binary' ;;
                        "current ar archive"*)
                            if [[ $path == *.a ]]; then reason='recognized static library'; fi ;;
                    esac
                fi
            fi
        fi
        if [[ -n $reason ]]; then
            # Exact local exclusion; do not alter tracked .gitignore files.
            if ! grep -Fxq -- "/$path" "$exclude"; then
                printf '\n# rrpk: recovered generated or upstream-ignored file\n/%s\n' "$path" >> "$exclude" || return
            fi
            if git -C "$dir" check-ignore -q -- "$path" || [[ $reason == 'already ignored by destination revision' ]]; then
                printf '[UPDATE  ] %s: preserving %s (%s; local exclusion)\n' "$dir" "$path" "$reason"
                continue
            fi
        fi
        blocked+=("$entry")
    done <<< "$dirty"
    if ((${#blocked[@]})); then
        printf '\n[ERROR   ] Cannot update %s: local changes need review.\n' "$dir" >&2
        for entry in "${blocked[@]}"; do
            if [[ ${entry:0:3} == '?? ' ]]; then
                printf '  Untracked (not recognized as safely ignorable): %s\n' "${entry:3}" >&2
            else
                printf '  Tracked/staged change: %s\n' "$entry" >&2
            fi
        done
        printf '  Inspect: git -C %q status --short\n' "$dir" >&2
        printf '  Keep intentional changes by committing them or using git -C %q stash push -u.\n' "$dir" >&2
        printf '  If an untracked file is a build artifact, report its path so its ignore rule can be fixed.\n' >&2
        printf '  No files were deleted or stashed. Resolve the listed changes and retry the original command.\n' >&2
        return 1
    fi
    return 0
)

# Discover remote HEAD rather than assuming every repository uses main.
rrpk_default_branch() {
    local result
    result=$(git -C "$1" ls-remote --symref origin HEAD) || return
    awk '$1=="ref:" && $3=="HEAD" {sub(/^refs\/heads\//,"",$2); print $2; exit}' <<< "$result"
}

rrpk_remote_branch_exists() {
    git -C "$1" ls-remote --exit-code --heads origin "refs/heads/$2" >/dev/null
}

rrpk_track_branch() {
    local dir=$1 branch=$2 mapping
    # Old --depth=1 clones track only the original branch. Add the new
    # mapping so normal git pull works after selecting a development branch.
    mapping="+refs/heads/$branch:refs/remotes/origin/$branch"
    if ! git -C "$dir" config --get-all remote.origin.fetch |
         grep -Fxq -e '+refs/heads/*:refs/remotes/origin/*' -e 'refs/heads/*:refs/remotes/origin/*' \
                    -e "$mapping" -e "${mapping#+}"; then
        git -C "$dir" config --add remote.origin.fetch "$mapping" || return
    fi
    git -C "$dir" branch --set-upstream-to="origin/$branch" "$branch" >/dev/null
}

# Resolve and fetch ALL targets before changing any existing working tree.
# A missing branch falls back only for the global -b shortcut. Explicit
# collection entries and tags are strict. Network/auth failures never fall back.
rrpk_select_refs() {
    local module dir kind value file rc sha current branch heads changed=0 matched=0 blocked=0
    local -a modules=()
    local -A kinds=() values=() target_kind=() target_value=() target_sha=()
    read -r -a modules <<< "$(rrpk_selected_sources)"
    case "$RRPK_REF_MODE" in
        branch|tag)
            rrpk_ref_ok "$RRPK_REF_MODE" "$RRPK_REF_VALUE" ||
                { rrpk_ref_error "Invalid $RRPK_REF_MODE: $RRPK_REF_VALUE"; return 1; } ;;
        collection)
            file=$(rrpk_collection_file "$RRPK_REF_VALUE") || return
            rrpk_collection_load "$file" || return ;;
        default) ;;
        *) rrpk_ref_error "No reference selection requested"; return 1 ;;
    esac

    mkdir -p src
    for module in "${modules[@]}"; do
        rrpk_clone_source "$module" || return
        dir="src/$module"
        rrpk_debian_excludes "$dir" || return
    done
    printf '\nResolving source collection (%s %s):\n' "$RRPK_REF_MODE" "$RRPK_REF_VALUE"
    for module in "${modules[@]}"; do
        dir="src/$module"
        case "$RRPK_REF_MODE" in
            branch)
                kind=branch; value=$RRPK_REF_VALUE
                if rrpk_remote_branch_exists "$dir" "$value"; then
                    matched=$((matched + 1))
                else
                    rc=$?
                    [[ $rc == 2 ]] || { rrpk_ref_error "Unable to query $module"; return 1; }
                    printf '  %s: branch %s absent; using remote default\n' "$module" "$value"
                    kind=default; value=-
                fi ;;
            tag) kind=tag; value=$RRPK_REF_VALUE ;;
            collection) kind=${kinds[$module]:-default}; value=${values[$module]:--} ;;
            default) kind=default; value=- ;;
        esac
        # v1.2-pre is a moving tester/stabilization collection, not an
        # immutable release snapshot. Prefer the current staging branch for
        # every source that publishes one, even when a shipped or local
        # collection file still pins an older commit. This ensures that the
        # documented '-c v1.2-pre' command never silently skips new work.
        # Reproducible daily/release collections retain their exact pins.
        if [[ $RRPK_REF_MODE == collection && $RRPK_REF_VALUE == v1.2-pre ]]; then
            if rrpk_remote_branch_exists "$dir" v1.2-pre; then
                if [[ $kind != branch || $value != v1.2-pre ]]; then
                    printf '[PIN CHECK] %-24s %s %s -> live v1.2-pre branch\n' \
                        "$module" "$kind" "$value"
                fi
                kind=branch; value=v1.2-pre
            else
                rc=$?
                [[ $rc == 2 ]] || { rrpk_ref_error "Unable to check staging branch for $module"; return 1; }
                if [[ $kind == commit ]]; then
                    printf '[PIN CHECK] %-24s no v1.2-pre branch; keeping explicit commit %.12s\n' \
                        "$module" "$value"
                fi
            fi
        fi
        if [[ $kind == default ]]; then
            value=$(rrpk_default_branch "$dir") || return
            if [[ -z $value ]]; then
                # Only tolerate empty optional repos, never missing core inputs.
                heads=$(git -C "$dir" ls-remote --heads origin) || return
                if [[ " $BUILD " != *" $module "* ]] &&
                   ! git -C "$dir" rev-parse --verify HEAD >/dev/null 2>&1 &&
                   [[ -z $heads ]]; then
                    printf '  %s: empty optional repository\n' "$module"
                    continue
                fi
                rrpk_ref_error "$module has no remote default branch"; return 1
            fi
            kind=branch
        fi
        case "$kind" in
            branch)
                git -C "$dir" fetch --no-tags origin \
                    "+refs/heads/$value:refs/remotes/origin/$value" || return
                sha=$(git -C "$dir" rev-parse --verify "refs/remotes/origin/$value^{commit}") || return
                if git -C "$dir" show-ref --verify --quiet "refs/heads/$value"; then
                    if ! git -C "$dir" merge-base --is-ancestor "refs/heads/$value" "$sha"; then
                        rrpk_ref_error "$module/$value is ahead, diverged or shallow without ancestry; refusing to reset it"
                        return 1
                    fi
                fi ;;
            tag)
                # Fetch without overwriting a local tag. Resolve the remote
                # tag from FETCH_HEAD; detect rewritten/conflicting tags.
                git -C "$dir" fetch --no-tags origin "refs/tags/$value" || return
                sha=$(git -C "$dir" rev-parse --verify 'FETCH_HEAD^{commit}') || return
                if git -C "$dir" show-ref --verify --quiet "refs/tags/$value"; then
                    current=$(git -C "$dir" rev-parse --verify "refs/tags/$value^{commit}") || return
                    [[ $current == "$sha" ]] ||
                        { rrpk_ref_error "$module: local tag $value differs from origin"; return 1; }
                else
                    git -C "$dir" fetch --no-tags origin "refs/tags/$value:refs/tags/$value" || return
                    [[ $(git -C "$dir" rev-parse "refs/tags/$value^{commit}") == "$sha" ]] || return 1
                fi ;;
            commit)
                if ! git -C "$dir" cat-file -e "$value^{commit}" 2>/dev/null; then
                    git -C "$dir" fetch --no-tags origin "$value" || return
                fi
                sha=$(git -C "$dir" rev-parse --verify "$value^{commit}") || return
                [[ $sha == "${value,,}" ]] || { rrpk_ref_error "Not a commit: $value"; return 1; } ;;
        esac
        target_kind[$module]=$kind
        target_value[$module]=$value
        target_sha[$module]=$sha
        printf '  %-24s %-6s %-24s %.12s\n' "$module" "$kind" "$value" "$sha"
        current=$(git -C "$dir" rev-parse --verify HEAD 2>/dev/null || :)
        branch=$(git -C "$dir" symbolic-ref --quiet --short HEAD || :)
        if [[ $current != "$sha" ]] ||
           { [[ $kind == branch ]] && [[ $branch != "$value" ]]; } ||
           { [[ $kind != branch ]] && [[ -n $branch ]]; }; then
            changed=1
        fi
    done
    if [[ $RRPK_REF_MODE == branch && $matched == 0 ]]; then
        rrpk_ref_error "Branch $RRPK_REF_VALUE was not found in any selected repository"
        return 1
    fi

    # All dirty-tree checks must pass before switching any existing worktree.
    for module in "${modules[@]}"; do
        [[ -v 'target_sha[$module]' ]] || continue
        rrpk_source_preflight "src/$module" "${target_sha[$module]}" || blocked=1
    done
    ((blocked == 0)) || return 1

    if ((changed)); then
        # Mark BEFORE switching so a partial switch or failed build cannot
        # reuse objects compiled against a different shared library ABI.
        mkdir -p .rrpk-build-state
        for module in "${modules[@]}"; do
            printf 'source selection changed\n' > ".rrpk-build-state/$module.pending" || return
            # Invalidate all build-type/scope stamps, not just the next one.
            rm -f -- .rrpk-build-state/"$module".*.version || return
        done
    fi
    for module in "${modules[@]}"; do
        [[ -v 'target_sha[$module]' ]] || continue
        dir="src/$module"; kind=${target_kind[$module]}
        value=${target_value[$module]}; sha=${target_sha[$module]}
        if [[ $kind == branch ]]; then
            if git -C "$dir" show-ref --verify --quiet "refs/heads/$value"; then
                git -C "$dir" switch --no-overwrite-ignore --no-guess "$value" || return
                git -C "$dir" merge --no-overwrite-ignore --ff-only "$sha" || return
            else
                git -C "$dir" switch --no-overwrite-ignore --no-track -c "$value" "$sha" || return
            fi
            rrpk_track_branch "$dir" "$value" || return
        else
            git -C "$dir" switch --no-overwrite-ignore --detach "$sha" || return
        fi
        rrpk_debian_excludes "$dir" || return
        git -C "$dir" submodule update --init --recursive || return
        [[ $(git -C "$dir" rev-parse HEAD) == "$sha" ]] ||
            { rrpk_ref_error "$module did not reach requested commit"; return 1; }
    done
    echo "Source selection complete."
}
