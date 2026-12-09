#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
. ./packaging/rebuild-state.sh
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }
# Keep the same default as the Debian packager; -jN overrides it.
jobs="${RRPK_BUILD_JOBS:-4}"
[[ $jobs =~ ^[1-9][0-9]*$ ]] || { echo "Invalid job count: $jobs" >&2; exit 2; }

./tools/update-all.sh "$@"

for x in ${BUILD}; do
    if [[ ($x == rustyrig-client && $RRPK_SCOPE == server) ||
          ($x == rustyrig-rrserver && $RRPK_SCOPE == client) ]]; then
        continue
    fi
    dir=src/$x
    source=$(sed -n 's/^Source:[[:space:]]*//p' "$dir/debian/control")

    echo "=== Building $source ($dir) ==="
    rrpk_rebuild_prepare "$x" "source.$RRPK_SCOPE"
    extras=()
    if [[ $x == rustyrig-modems ]]; then
        extras=("WITH_SSTV=${WITH_SSTV:-no}")
    elif [[ $x == rustyrig-fw ]]; then
        extras=("BUILD_RRSERVER=false" "BUILD_RRCLIENT=false" "USE_GTK=false")
    fi
    make -C "$dir" -j"$jobs" world "${extras[@]}"

    echo "******************************"
    echo "* We will continue with sudo *"
    echo "* Press ^C (ctrl-c) to abort *"
    echo "******************************"
    echo ""
    echo "=== Installing $source ==="
    sudo make -C "$dir" install "${extras[@]}"
    if [[ $x == rustyrig-fw ]]; then
        # Independent workers use installed rustyrig-worker.pc and headers.
        sudo make -C "$dir" install-dev
    fi
    rrpk_rebuild_complete "$x" "source.$RRPK_SCOPE"
done

# Independent source repositories don't expose the core's 'world' target.
# Add-ons only become active when they have their own install contract.
while IFS= read -r x; do
    dir="src/$x"
    [[ -d "$dir" && -f "$dir/Makefile" ]] || continue
    echo "=== Building optional add-on $x ($dir) ==="
    make -C "$dir" -j"$jobs" all
    echo "=== Installing optional add-on $x ==="
    sudo make -C "$dir" install
done < <(rrpk_optional_source_modules)
