#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
. ./packaging/rebuild-state.sh
. packaging/report.sh
rrpk_report_begin 'SOURCE BUILD'
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }
# Keep the same default as the Debian packager; -jN overrides it.
jobs="${RRPK_BUILD_JOBS:-4}"
[[ $jobs =~ ^[1-9][0-9]*$ ]] || { echo "Invalid job count: $jobs" >&2; exit 2; }

./tools/update-all.sh "$@"
rrpk_build_authenticate
build_started=$SECONDS
rrpk_apply_load_limit
rrpk_note step CONFIG "Make load limit: ${RRPK_BUILD_LOAD:-inherited/default}"

for x in ${BUILD}; do
    if [[ ($x == rustyrig-client && $RRPK_SCOPE == server) ||
          ($x == rustyrig-rrserver && $RRPK_SCOPE == client) ]]; then
        continue
    fi
    dir=src/$x
    source=$(sed -n 's/^Source:[[:space:]]*//p' "$dir/debian/control")

    RRPK_REPORT_STAGE="building $source"
    echo "=== Building $source ($dir) ==="
    rrpk_rebuild_prepare "$x" "source.$RRPK_SCOPE"
    extras=()
    if [[ $x == rustyrig-modems ]]; then
        extras=("WITH_SSTV=${WITH_SSTV:-no}")
    fi
    make -C "$dir" -j"$jobs" world "${extras[@]}"

    echo "******************************"
    echo "* We will continue with sudo *"
    echo "* Press ^C (ctrl-c) to abort *"
    echo "******************************"
    echo ""
    RRPK_REPORT_STAGE="installing $source"
    echo "=== Installing $source ==="
    sudo make -C "$dir" install "${extras[@]}"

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
rrpk_banner success "SOURCE BUILD COMPLETE" "All selected source components built and installed." "Elapsed: $(rrpk_duration "$((SECONDS-build_started))")"
