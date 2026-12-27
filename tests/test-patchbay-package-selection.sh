#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export RRPK_CONFIG_FILE
RRPK_CONFIG_FILE=$(mktemp)
trap 'rm -f "$RRPK_CONFIG_FILE"' EXIT
. .modules
. .package-scope.sh
. packaging/build-schedule.sh
rrpk_scope_parse --package librustyrig-patchbay-core -j8
[[ $RRPK_PACKAGE_TARGET == librustyrig-patchbay ]]
[[ $RRPK_PACKAGE_BINARY == core ]]
[[ $RRPK_BUILD_JOBS == 8 ]]
selected=$(rrpk_selected_build_modules | paste -sd' ' -)
[[ $selected == "librustyaxe librustyrig-patchbay" ]] || {
    echo "Unexpected core-only closure: $selected" >&2
    exit 1
}
profile=$(rrpk_module_build_profiles librustyrig-patchbay)
[[ $profile == pkg.rrpb.core-only ]] || {
    echo "Wrong profile: $profile" >&2
    exit 1
}
sources=$(rrpk_selected_sources)
[[ $sources == "$selected" ]] || {
    echo "Unexpected optional sources in targeted build: $sources" >&2
    exit 1
}
rrpk_scope_parse --package librustyrig-patchbay-core --with-dependants
[[ -z $RRPK_PACKAGE_BINARY ]] || {
    echo "Dependent rebuild incorrectly retained core-only profile" >&2
    exit 1
}
profile=$(rrpk_module_build_profiles librustyrig-patchbay)
[[ -z $profile ]] || {
    echo "Dependent rebuild incorrectly narrowed source profile: $profile" >&2
    exit 1
}
if rrpk_scope_parse --package not-a-package >/dev/null 2>&1; then
    echo "Unknown package selector unexpectedly accepted" >&2
    exit 1
fi
# Existing configs omit new settings; defaults must remain backward compatible.
rrpk_scope_parse --package librustyrig-patchbay
[[ $RRPK_BUILD_JOBS == 4 && -z $RRPK_BUILD_LOAD ]]
rrpk_config_load
RRPK_CFG_JOBS=8
RRPK_CFG_LOAD=unlimited
rrpk_config_save
rrpk_scope_parse --package librustyrig-patchbay
[[ $RRPK_BUILD_JOBS == 8 && $RRPK_BUILD_LOAD == unlimited ]]
rrpk_scope_parse --package librustyrig-patchbay -j3 -l2.5
[[ $RRPK_BUILD_JOBS == 3 && $RRPK_BUILD_LOAD == 2.5 ]]
rrpk_config_load
RRPK_CFG_JOBS=5
RRPK_CFG_LOAD=inherit
rrpk_config_save
rrpk_scope_parse --package librustyrig-patchbay
[[ $RRPK_BUILD_JOBS == 5 && -z $RRPK_BUILD_LOAD ]]
rrpk_config_load
RRPK_CFG_LOAD=unlimited
sig1=$(rrpk_config_signature)
RRPK_CFG_JOBS=3
RRPK_CFG_LOAD=2
sig2=$(rrpk_config_signature)
[[ $sig1 == "$sig2" ]]
# Runtime block families now own their DSP SDK and need no librustyrig build.
for family in audio dsp filters detectors switches logic routing timers meters generators; do
    rrpk_scope_parse --package "librustyrig-patchbay-$family"
    [[ $RRPK_PACKAGE_BINARY == "$family" ]]
    [[ $(rrpk_module_build_profiles librustyrig-patchbay) == "pkg.rrpb.$family-only" ]]
    [[ $(rrpk_schedule_wave librustyrig-patchbay) == 1 ]]
    [[ $(rrpk_selected_build_modules | paste -sd' ' -) == "librustyaxe librustyrig-patchbay" ]]
done
rrpk_scope_parse --package librustyrig-patchbay-core
[[ $(rrpk_schedule_wave librustyrig-patchbay) == 1 ]]
[[ $(rrpk_selected_build_modules | paste -sd' ' -) == "librustyaxe librustyrig-patchbay" ]]
rrpk_scope_parse --package librustyrig-patchbay
[[ $(rrpk_schedule_wave librustyrig-patchbay) == 1 ]]
rrpk_schedule_validate $(rrpk_selected_build_modules)

# The prerelease collection must remain a moving branch set, not release pins.
. scripts/source-refs.sh
declare -A kinds=() values=()
rrpk_collection_load "$(rrpk_collection_file v1.2.1-pre)"
for name in librustyaxe librustyrig-patchbay librrprotocol callsign-lookup \
            librustyrig rustyrig-rrserver rustyrig-client \
            rustyrig-rrbridge rustyrig-modems rustyrig-modems-gpl3; do
    [[ ${kinds[$name]:-} == branch ]]
    [[ ${values[$name]:-} == v1.2.1-pre ]]
done
[[ ${kinds[rustyrig-testdata]:-} == default ]]
rrpk_scope_parse --package rustyrig-client
closure=$(rrpk_selected_build_modules | paste -sd' ' -)
[[ $closure == "librustyaxe librustyrig-patchbay librrprotocol librustyrig rustyrig-client" ]] || {
    echo "Client must build with patchbay SDK first: $closure" >&2
    exit 1
}
rrpk_schedule_validate $(rrpk_selected_build_modules)
rrpk_scope_parse --package rustyrig-rrserver
closure=$(rrpk_selected_build_modules | paste -sd' ' -)
[[ $closure == "librustyaxe librustyrig-patchbay librrprotocol librustyrig rustyrig-rrserver" ]] || {
    echo "Server must build with patchbay SDK first: $closure" >&2
    exit 1
}
rrpk_schedule_validate $(rrpk_selected_build_modules)
echo 'PASS: patchbay packages, client/server SDK dependency, rolling v1.2.1-pre refs'
