#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export RRPK_CONFIG_FILE
RRPK_CONFIG_FILE=$(mktemp)
trap 'rm -f "$RRPK_CONFIG_FILE"' EXIT
. .modules
. .package-scope.sh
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
echo 'PASS: patchbay package targeting, source closure and profiles'
