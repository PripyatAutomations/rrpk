#!/usr/bin/env bash
# Version-triggered full-rebuild state for rrpk build entry points.
# Source this from scripts that have already cd'd to the rrpk root.
# State is local to the maintainer checkout, not part of any release commit.
RRPK_REBUILD_DIR="${PWD}/.rrpk-build-state"

rrpk_rebuild_version() {
    local module=$1 version
    # Core RustyRig repositories use .version; optional standalone Debian
    # modules may follow the standard debian/changelog release version.
    if [[ -f "src/$module/.version" ]]; then
        IFS= read -r version < "src/$module/.version"
    elif [[ -f "src/$module/debian/changelog" ]]; then
        version=$(cd "src/$module" && dpkg-parsechangelog -S Version) || return 1
    else
        echo "No .version or debian/changelog in src/$module" >&2
        return 1
    fi
    [[ -n $version ]] || {
        echo "Empty version for $module" >&2
        return 1
    }
    printf '%s' "$version"
}

# A package version can stay constant across source commits. Git HEAD is the
# authoritative build input; mtimes can be unchanged after checkout, restore,
# or source copying. Dirty trees are handled by the build cache key separately.
rrpk_rebuild_head() {
    local module=$1
    git -C "src/$module" rev-parse --verify HEAD
}

rrpk_rebuild_mark_pending() {
    local module=$1 version
    version=$(rrpk_rebuild_version "$module") || return
    mkdir -p "$RRPK_REBUILD_DIR"
    printf '%s\n' "$version" > "$RRPK_REBUILD_DIR/$module.pending"
    echo "Marked $module $version for a full rebuild on the next build (no build started)."
}

# The client emits GCC dependency files for every compiled GTK/core object.
# When present, a header change should rebuild only including objects, not
# delete the entire tree. Fail closed if the dependency inventory is incomplete.
rrpk_rebuild_client_depfiles_ready() {
    local module=$1 object found=0
    [[ $module == rustyrig-client ]] || return 1
    [[ -d src/$module/build/rrclient ]] || return 1
    while IFS= read -r -d '' object; do
        found=1
        [[ -s ${object%.o}.d ]] || return 1
    done < <(find "src/$module/build/rrclient" -type f -name '*.o' -print0)
    ((found))
}

# The stamp is scoped by build type and target family. A --with-client
# build must not claim to have rebuilt the server (or vice versa).
rrpk_rebuild_prepare() {
    local module=$1 scope=$2 version previous='' marker
    local head previous_head='' head_marker
    version=$(rrpk_rebuild_version "$module") || return
    head=$(rrpk_rebuild_head "$module") || return
    marker="$RRPK_REBUILD_DIR/$module.$scope.version"
    head_marker="$RRPK_REBUILD_DIR/$module.$scope.head"
    if [[ -f $marker ]]; then IFS= read -r previous < "$marker"; fi
    if [[ -f $head_marker ]]; then IFS= read -r previous_head < "$head_marker"; fi
    local full_clean=0 reason='' changed='' changed_path
    local -a paths=()
    if [[ -e $RRPK_REBUILD_DIR/$module.pending ]]; then
        full_clean=1
        reason='explicit rebuild pending'
    elif [[ $version != "$previous" || -z $previous_head ]]; then
        full_clean=1
        reason='version changed or no successful baseline'
    elif [[ $head != "$previous_head" ]]; then
        if ! git -C "src/$module" cat-file -e "$previous_head^{commit}" 2>/dev/null ||
           ! git -C "src/$module" merge-base --is-ancestor "$previous_head" "$head"; then
            full_clean=1
            reason='source history rewritten or previous revision unavailable'
        elif ! changed=$(git -C "src/$module" diff --name-only --diff-filter=ACMRTD "$previous_head" "$head"); then
            full_clean=1
            reason='cannot inspect changed build inputs'
        elif [[ -n $changed ]] && grep -Eq '(^|/)(Makefile|GNUmakefile|CMakeLists.txt|meson.build|configure|configure.ac|debian/(rules|control))$|\.(mk|in)$' <<< "$changed"; then
            full_clean=1
            reason='build recipe changed'
        elif [[ -n $changed ]] &&
             grep -Eq '\.(h|hh|hpp)$' <<< "$changed" &&
             ! rrpk_rebuild_client_depfiles_ready "$module"; then
            full_clean=1
            reason='header changed without complete compiler dependency files'
        elif git -C "src/$module" diff --name-only --diff-filter=D "$previous_head" "$head" |
             grep -q .; then
            full_clean=1
            reason='source file deleted'
        else
            # Git checkout can preserve/replay timestamps. Force changed
            # tracked source files newer than their existing object files so
            # make/deb can do a genuine incremental rebuild.
            mapfile -d '' -t paths < <(
                git -C "src/$module" diff --name-only -z --diff-filter=ACMRT \
                    "$previous_head" "$head"
            )
            for changed_path in "${paths[@]}"; do
                [[ -f src/$module/$changed_path ]] ||
                    continue
                touch -c -- "src/$module/$changed_path"
            done
            if declare -F rrpk_note >/dev/null; then
                rrpk_note step INCR "$module ($scope, source changed; preserving compiler objects)"
            else
                echo "=== Incremental rebuild: $module ($scope, source changed; preserving compiler objects) ==="
            fi
        fi
    fi
    if ((full_clean)); then
        if declare -F rrpk_note >/dev/null; then
            rrpk_note warn CLEAN "$module ($scope: $reason)"
        else
            echo "=== Full rebuild required: $module ($scope: $reason) ==="
        fi
        # Keep pending and last-good markers intact until build/install
        # succeeds. Failed builds still retry the appropriate cleanup.
        if grep -Eq '^[[:space:]]*distclean[[:space:]]*:' \
            "src/$module/Makefile" "src/$module/GNUmakefile" 2>/dev/null; then
            make -C "src/$module" distclean
        else
            make -C "src/$module" clean
        fi
    fi
}

rrpk_rebuild_complete() {
    local module=$1 scope=$2 version head temp temp_head
    version=$(rrpk_rebuild_version "$module") || return
    head=$(rrpk_rebuild_head "$module") || return
    mkdir -p "$RRPK_REBUILD_DIR"
    temp=$(mktemp "$RRPK_REBUILD_DIR/$module.$scope.XXXXXX")
    temp_head=$(mktemp "$RRPK_REBUILD_DIR/$module.$scope.XXXXXX")
    printf '%s\n' "$version" > "$temp"
    printf '%s\n' "$head" > "$temp_head"
    mv -f -- "$temp" "$RRPK_REBUILD_DIR/$module.$scope.version"
    mv -f -- "$temp_head" "$RRPK_REBUILD_DIR/$module.$scope.head"
    rm -f -- "$RRPK_REBUILD_DIR/$module.pending"
}
 <<< "$changed"; then
            full_clean=1
            reason='build recipe changed'
        elif [[ -n $changed ]] &&
             grep -Eq '\\.(h|hh|hpp)
        elif git -C "src/$module" diff --name-only --diff-filter=D "$previous_head" "$head" |
             grep -q .; then
            full_clean=1
            reason='source file deleted'
        else
            # Git checkout can preserve/replay timestamps. Force changed
            # tracked source files newer than their existing object files so
            # make/deb can do a genuine incremental rebuild.
            mapfile -d '' -t paths < <(
                git -C "src/$module" diff --name-only -z --diff-filter=ACMRT \
                    "$previous_head" "$head"
            )
            for changed_path in "${paths[@]}"; do
                [[ -f src/$module/$changed_path ]] ||
                    continue
                touch -c -- "src/$module/$changed_path"
            done
            if declare -F rrpk_note >/dev/null; then
                rrpk_note step INCR "$module ($scope, source changed; preserving compiler objects)"
            else
                echo "=== Incremental rebuild: $module ($scope, source changed; preserving compiler objects) ==="
            fi
        fi
    fi
    if ((full_clean)); then
        if declare -F rrpk_note >/dev/null; then
            rrpk_note warn CLEAN "$module ($scope: $reason)"
        else
            echo "=== Full rebuild required: $module ($scope: $reason) ==="
        fi
        # Keep pending and last-good markers intact until build/install
        # succeeds. Failed builds still retry the appropriate cleanup.
        if grep -Eq '^[[:space:]]*distclean[[:space:]]*:' \
            "src/$module/Makefile" "src/$module/GNUmakefile" 2>/dev/null; then
            make -C "src/$module" distclean
        else
            make -C "src/$module" clean
        fi
    fi
}

rrpk_rebuild_complete() {
    local module=$1 scope=$2 version head temp temp_head
    version=$(rrpk_rebuild_version "$module") || return
    head=$(rrpk_rebuild_head "$module") || return
    mkdir -p "$RRPK_REBUILD_DIR"
    temp=$(mktemp "$RRPK_REBUILD_DIR/$module.$scope.XXXXXX")
    temp_head=$(mktemp "$RRPK_REBUILD_DIR/$module.$scope.XXXXXX")
    printf '%s\n' "$version" > "$temp"
    printf '%s\n' "$head" > "$temp_head"
    mv -f -- "$temp" "$RRPK_REBUILD_DIR/$module.$scope.version"
    mv -f -- "$temp_head" "$RRPK_REBUILD_DIR/$module.$scope.head"
    rm -f -- "$RRPK_REBUILD_DIR/$module.pending"
}
 <<< "$changed" &&
             ! rrpk_rebuild_client_depfiles_ready "$module"; then
            full_clean=1
            reason='header changed without complete compiler dependency files'
        elif git -C "src/$module" diff --name-only --diff-filter=D "$previous_head" "$head" |
             grep -q .; then
            full_clean=1
            reason='source file deleted'
        else
            # Git checkout can preserve/replay timestamps. Force changed
            # tracked source files newer than their existing object files so
            # make/deb can do a genuine incremental rebuild.
            mapfile -d '' -t paths < <(
                git -C "src/$module" diff --name-only -z --diff-filter=ACMRT \
                    "$previous_head" "$head"
            )
            for changed_path in "${paths[@]}"; do
                [[ -f src/$module/$changed_path ]] ||
                    continue
                touch -c -- "src/$module/$changed_path"
            done
            if declare -F rrpk_note >/dev/null; then
                rrpk_note step INCR "$module ($scope, source changed; preserving compiler objects)"
            else
                echo "=== Incremental rebuild: $module ($scope, source changed; preserving compiler objects) ==="
            fi
        fi
    fi
    if ((full_clean)); then
        if declare -F rrpk_note >/dev/null; then
            rrpk_note warn CLEAN "$module ($scope: $reason)"
        else
            echo "=== Full rebuild required: $module ($scope: $reason) ==="
        fi
        # Keep pending and last-good markers intact until build/install
        # succeeds. Failed builds still retry the appropriate cleanup.
        if grep -Eq '^[[:space:]]*distclean[[:space:]]*:' \
            "src/$module/Makefile" "src/$module/GNUmakefile" 2>/dev/null; then
            make -C "src/$module" distclean
        else
            make -C "src/$module" clean
        fi
    fi
}

rrpk_rebuild_complete() {
    local module=$1 scope=$2 version head temp temp_head
    version=$(rrpk_rebuild_version "$module") || return
    head=$(rrpk_rebuild_head "$module") || return
    mkdir -p "$RRPK_REBUILD_DIR"
    temp=$(mktemp "$RRPK_REBUILD_DIR/$module.$scope.XXXXXX")
    temp_head=$(mktemp "$RRPK_REBUILD_DIR/$module.$scope.XXXXXX")
    printf '%s\n' "$version" > "$temp"
    printf '%s\n' "$head" > "$temp_head"
    mv -f -- "$temp" "$RRPK_REBUILD_DIR/$module.$scope.version"
    mv -f -- "$temp_head" "$RRPK_REBUILD_DIR/$module.$scope.head"
    rm -f -- "$RRPK_REBUILD_DIR/$module.pending"
}
