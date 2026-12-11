#!/bin/bash
set -euo pipefail
shopt -s nullglob

cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

# A scoped clean must not discard .deb files belonging to the other side.
# The projects share build objects, so distclean still cleans each source.
rm -f -- src/*.{deb,udeb,buildinfo,changes}
if [[ "$RRPK_SCOPE" == all ]]; then
    rm -f -- deb/*.{deb,udeb,buildinfo,changes}
else
    for deb in deb/*.deb; do
        package=$(dpkg-deb -f "$deb" Package)
        if rrpk_scope_package "$package"; then
            rm -f -- "$deb"
        fi
    done
fi

# A partially cleaned deb/ is not a validated complete build. Keep the
# independent last-good/ snapshot untouched.
rm -f -- deb/.rrpk-good.sha256
# Distclean also invalidates previously verified incremental build inputs.
rm -rf -- deb/.rrpk-build-cache

# Clean only the sources selected by the current build manifest. A
# client-only cleanup must not require an unfetched server checkout.
mapfile -t source_modules < <(rrpk_selected_build_modules)
for x in "${source_modules[@]}"; do
    dir="src/$x"
    [[ -d $dir ]] || {
        echo "Missing source directory: $dir" >&2
        exit 1
    }

    echo "=== Cleaning $x ==="
    make -C "$dir" distclean
done

# Optional independent packages can now expose distclean too; older ones
# may only implement clean.
# Never fail a reinstall just because a brand-new optional repo was not
# cloned, or lacks the expected build rules.
while IFS= read -r x; do
    dir="src/$x"
    [[ -d "$dir" && -f "$dir/Makefile" ]] || continue
    echo "=== Cleaning optional $x ==="
    if grep -Eq '^[[:space:]]*distclean[[:space:]]*:' "$dir/Makefile" "$dir/GNUmakefile" 2>/dev/null; then
        make -C "$dir" distclean
    else
        make -C "$dir" clean
    fi
done < <(rrpk_optional_source_modules)
