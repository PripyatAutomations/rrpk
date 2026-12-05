#!/usr/bin/env bash
# Version-triggered full-rebuild state for rrpk build entry points.
# Source this from scripts that have already cd'd to the rrpk root.
# State is local to the maintainer checkout, not part of any release commit.
RRPK_REBUILD_DIR="${PWD}/.rrpk-build-state"

rrpk_rebuild_version() {
    local module=$1 version
    [[ -f "src/$module/.version" ]] || {
        echo "Missing src/$module/.version" >&2
        return 1
    }
    IFS= read -r version < "src/$module/.version"
    [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-rc[0-9]+)?$ ]] || {
        echo "Invalid version for $module: $version" >&2
        return 1
    }
    printf '%s' "$version"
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
    version=$(rrpk_rebuild_version "$module") || return
    marker="$RRPK_REBUILD_DIR/$module.$scope.version"
    if [[ -f $marker ]]; then IFS= read -r previous < "$marker"; fi
    if [[ -e $RRPK_REBUILD_DIR/$module.pending || $version != "$previous" ]]; then
        echo "=== Full rebuild required: $module ($scope, ${previous:-unbuilt} -> $version) ==="
        # Leave the pending marker and previous successful stamp intact until
        # the build AND installation succeed. A failure will retry distclean.
        make -C "src/$module" distclean
    fi
}

rrpk_rebuild_complete() {
    local module=$1 scope=$2 version temp
    version=$(rrpk_rebuild_version "$module") || return
    mkdir -p "$RRPK_REBUILD_DIR"
    temp=$(mktemp "$RRPK_REBUILD_DIR/$module.$scope.XXXXXX")
    printf '%s\n' "$version" > "$temp"
    mv -f -- "$temp" "$RRPK_REBUILD_DIR/$module.$scope.version"
    rm -f -- "$RRPK_REBUILD_DIR/$module.pending"
}
