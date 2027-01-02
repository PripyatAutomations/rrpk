#!/usr/bin/env bash
# Collection-aware source resolution, validation and checkout application.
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

    rrpk_quarantine_retired_source || return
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
        # Honor collection declarations: dev tracks moving upstream defaults;
        # release/prerelease collections pin immutable source commits.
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
