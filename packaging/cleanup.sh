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

# Repositories in the split tree do not all implement distclean.
# Detect their supported targets without running make: even make -qp
# expands package probes which can fail after earlier libraries are cleaned.
rrpk_clean_source() {
    local dir=$1 target=clean
    if grep -Eq '^[[:space:]]*distclean[[:space:]]*:' "$dir/Makefile" "$dir/GNUmakefile" "$dir/makefile" 2>/dev/null; then
        target=distclean
    fi
    echo "=== Cleaning ${dir#src/} ($target) ==="
    make -C "$dir" "$target"
}

# Clean only selected sources. A client-only cleanup must not require
# an unfetched server checkout.
mapfile -t source_modules < <(rrpk_selected_build_modules)
for x in "${source_modules[@]}"; do
    dir="src/$x"
    [[ -d $dir ]] || {
        echo "Missing source directory: $dir" >&2
        exit 1
    }
    rrpk_clean_source "$dir"
done

# Optional independent packages can be absent without failing cleanup.
while IFS= read -r x; do
    dir="src/$x"
    [[ -d "$dir" && ( -f "$dir/Makefile" || -f "$dir/GNUmakefile" || -f "$dir/makefile" ) ]] || continue
    rrpk_clean_source "$dir"
done < <(rrpk_optional_source_modules)
