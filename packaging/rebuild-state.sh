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
    if [[ -e $RRPK_REBUILD_DIR/$module.pending ||
          $version != "$previous" || $head != "$previous_head" ]]; then
        if declare -F rrpk_note >/dev/null; then
            rrpk_note warn CLEAN "$module ($scope, version ${previous:-unbuilt} -> $version, source ${previous_head:-unbuilt} -> $head)"
        else
            echo "=== Full rebuild required: $module ($scope, version ${previous:-unbuilt} -> $version, source ${previous_head:-unbuilt} -> $head) ==="
        fi
        # Leave the pending marker and previous successful stamp intact until
        # the build AND installation succeed. A failure will retry distclean.
        # Optional modules often only define clean. Try the stronger
        # target when supplied; never fail solely because it is absent.
        if grep -Eq '^[[:space:]]*distclean[[:space:]]*:' "src/$module/Makefile" "src/$module/GNUmakefile" 2>/dev/null; then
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
