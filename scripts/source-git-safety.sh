#!/usr/bin/env bash
# Clone, ignore rules, dirty-tree preflight and remote branch helpers.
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

# Recover only a proven rrpk packaging version bump after an interrupted
# Debian build. A normal build's EXIT trap restores the tracked changelog,
# but SIGKILL/power loss can strand the generated +rN first-line suffix.
# Any actual release note/metadata edit remains protected by preflight.
rrpk_recover_build_changelog() (
    local dir=$1 status first original package release version suffix backup lock
    [[ -f "$dir/debian/changelog" && ! -L "$dir/debian/changelog" ]] || return 0
    # Never touch staged changes, and only act on an unstaged modification.
    [[ -z $(git -C "$dir" diff --cached --name-only -- debian/changelog) ]] || return 0
    git -C "$dir" diff --quiet -- debian/changelog && return 0
    [[ $(git -C "$dir" status --porcelain -- debian/changelog) == ' M debian/changelog' ]] || return 0
    lock=$(git -C "$dir" rev-parse --git-path rrpk-deb-build.lock) || return 1
    exec 9>"$lock" || return 1
    if ! flock -n 9; then
        printf '[UPDATE  ] %s: Debian packaging still holds the changelog lock\n' "$dir" >&2
        return 0
    fi
    original=$(mktemp) || return 1
    trap 'rm -f -- "$original"' EXIT
    git -C "$dir" show HEAD:debian/changelog > "$original" || return 0
    IFS= read -r first < "$dir/debian/changelog" || return 0
    IFS= read -r release < "$original" || return 0
    local headline_pattern='^([^[:space:]]+)[[:space:]]+\\(([^)]*)\\)(.*)$'
    local revision_pattern='^(.+)\\+r([1-9][0-9]*)$'
    [[ $first =~ $headline_pattern ]] || return 0
    package=${BASH_REMATCH[1]}
    version=${BASH_REMATCH[2]}
    suffix=${BASH_REMATCH[3]}
    [[ $version =~ $revision_pattern ]] || return 0
    local base=${BASH_REMATCH[1]}
    # Confirm every byte other than the generated version, including
    # release notes, maintainer metadata, whitespace and newlines.
    [[ $release == "$package ($base)$suffix" ]] || return 0
    local normalized
    normalized=$(mktemp) || return 1
    trap 'rm -f -- "$original" "$normalized"' EXIT
    sed -E "1s/\\([^)]*\\)/($base)/" "$dir/debian/changelog" > "$normalized" || return 1
    cmp -s "$original" "$normalized" || return 0
    # Preserve the exact original bytes outside the worktree as a safety
    # snapshot. git show restores the committed baseline, never a guess.
    backup=$(git -C "$dir" rev-parse --git-path rrpk-recovered-changelog) || return 1
    cp -p -- "$dir/debian/changelog" "$backup" || return 1
    cp -- "$original" "$dir/debian/changelog" || return 1
    printf '[UPDATE  ] %s: recovered interrupted rrpk +rN changelog (backup: %s)\n' "$dir" "$backup"
)

# Only repair untracked paths. Never stash, delete, or reset source edits.
# Inspect destination ignore rules in a disposable Git tree.
rrpk_source_preflight() (
    local dir=$1 sha=$2 dirty scratch entry path mode description exclude reason destination
    local -a blocked=()
    rrpk_recover_build_changelog "$dir" || return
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


    local revision_pattern='^(.+)\\+r([1-9][0-9]*)
    # Confirm every byte other than the generated version, including
    # release notes, maintainer metadata, whitespace and newlines.
    [[ $release == "$package (${BASH_REMATCH[1]})$suffix" ]] || return 0
    local normalized
    normalized=$(mktemp) || return 1
    trap 'rm -f -- "$original" "$normalized"' EXIT
    sed "1s/(${version//\\/\\\\})/(${BASH_REMATCH[1]})/" "$dir/debian/changelog" > "$normalized" || return 1
    cmp -s "$original" "$normalized" || return 0
    # Preserve the exact original bytes outside the worktree as a safety
    # snapshot. git show restores the committed baseline, never a guess.
    backup=$(git -C "$dir" rev-parse --git-path rrpk-recovered-changelog) || return 1
    cp -p -- "$dir/debian/changelog" "$backup" || return 1
    cp -- "$original" "$dir/debian/changelog" || return 1
    printf '[UPDATE  ] %s: recovered interrupted rrpk +rN changelog (backup: %s)\n' "$dir" "$backup"
)

# Only repair untracked paths. Never stash, delete, or reset source edits.
# Inspect destination ignore rules in a disposable Git tree.
rrpk_source_preflight() (
    local dir=$1 sha=$2 dirty scratch entry path mode description exclude reason destination
    local -a blocked=()
    rrpk_recover_build_changelog "$dir" || return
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


    [[ $first =~ $headline_pattern ]] || return 0
    package=${BASH_REMATCH[1]}
    version=${BASH_REMATCH[2]}
    suffix=${BASH_REMATCH[3]}
    [[ $version =~ $revision_pattern ]] || return 0
    local base=${BASH_REMATCH[1]}
    # Confirm every byte other than the generated version, including
    # release notes, maintainer metadata, whitespace and newlines.
    [[ $release == "$package (${BASH_REMATCH[1]})$suffix" ]] || return 0
    local normalized
    normalized=$(mktemp) || return 1
    trap 'rm -f -- "$original" "$normalized"' EXIT
    sed "1s/(${version//\\/\\\\})/(${BASH_REMATCH[1]})/" "$dir/debian/changelog" > "$normalized" || return 1
    cmp -s "$original" "$normalized" || return 0
    # Preserve the exact original bytes outside the worktree as a safety
    # snapshot. git show restores the committed baseline, never a guess.
    backup=$(git -C "$dir" rev-parse --git-path rrpk-recovered-changelog) || return 1
    cp -p -- "$dir/debian/changelog" "$backup" || return 1
    cp -- "$original" "$dir/debian/changelog" || return 1
    printf '[UPDATE  ] %s: recovered interrupted rrpk +rN changelog (backup: %s)\n' "$dir" "$backup"
)

# Only repair untracked paths. Never stash, delete, or reset source edits.
# Inspect destination ignore rules in a disposable Git tree.
rrpk_source_preflight() (
    local dir=$1 sha=$2 dirty scratch entry path mode description exclude reason destination
    local -a blocked=()
    rrpk_recover_build_changelog "$dir" || return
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

