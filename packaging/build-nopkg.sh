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
rrpk_config_require_buildable || exit $?
# Keep the same default as the Debian packager; -jN overrides it.
. packaging/build-config.sh
jobs="${RRPK_BUILD_JOBS:-$(rrpk_config_cpu_jobs)}"
[[ $jobs =~ ^[1-9][0-9]*$ ]] || { echo "Invalid job count: $jobs" >&2; exit 2; }

./scripts/update-all.sh "$@" || { status=$?; trap - EXIT; exit "$status"; }
rrpk_build_authenticate
build_started=$SECONDS
rrpk_apply_load_limit
rrpk_note step CONFIG "Make load limit: ${RRPK_BUILD_LOAD:-inherited/default}"

mapfile -t source_modules < <(rrpk_selected_build_modules)
for x in "${source_modules[@]}"; do
    dir=src/$x
    source=$(sed -n 's/^Source:[[:space:]]*//p' "$dir/debian/control")

    RRPK_REPORT_STAGE="building $source"
    echo "=== Building $source ($dir) ==="
    rrpk_rebuild_prepare "$x" "source.$RRPK_SCOPE"
    extras=()
    case "$x" in
        librustyrig)
            extras+=("WITH_LV2DSP=$([[ $RRPK_CFG_LV2DSP == 1 ]] && echo yes || echo no)") ;;
        librustyaxe)
            if ((!RRPK_CFG_CLIENT)); then extras+=(WITH_UI=false); fi
            if ((!RRPK_CFG_CLIENT_GTK || !RRPK_CFG_CLIENT)); then extras+=(WITH_GTK=false); fi
            if ((!RRPK_CFG_PULSE)); then extras+=(WITH_PULSE=false); fi
            if ((!RRPK_CFG_ALSA)); then extras+=(WITH_ALSA=false); fi ;;
        rustyrig-rrserver)
            if ((!RRPK_CFG_SERVER_HAMLIB)); then extras+=(WITH_HAMLIB=no); else extras+=(WITH_HAMLIB=yes); fi
            if ((!RRPK_CFG_SERVER_GPSD)); then extras+=(USE_GPSD=false); fi
            if ((RRPK_CFG_SERVER_SBITX)); then extras+=(USE_SBITX=true USE_GPIO=true); else extras+=(USE_SBITX=false); fi
            if ((!RRPK_CFG_SERVER_GPIO && !RRPK_CFG_SERVER_SBITX)); then extras+=(USE_GPIO=false); fi
            if ((!RRPK_CFG_SERVER_RTLSDR)); then extras+=(USE_RTLSDR=false); fi ;;
        rustyrig-client)
            if ((!RRPK_CFG_CLIENT_GTK)); then extras+=(USE_GTK=false); fi
            if ((!RRPK_CFG_CLIENT_OPENGL)); then extras+=(USE_OPENGL=false); fi
            if ((!RRPK_CFG_CLIENT_RTLSDR)); then extras+=(USE_RTLSDR=false); fi ;;
        rustyrig-modems)
            # Follow the same saved modem choice as Debian packaging.
            # Explicit WITH_SSTV still supports opt-out for local/CI builds.
            if [[ -n ${WITH_SSTV+x} ]]; then
                extras+=("WITH_SSTV=$WITH_SSTV")
            elif ((RRPK_CFG_MODEM_SSTV)); then
                extras+=(WITH_SSTV=yes)
            else
                extras+=(WITH_SSTV=no)
            fi ;;
    esac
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
