#!/usr/bin/env bash
# No root or real installation: real fixture .debs, mocked installed state.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
. "$root/packaging/build-cache.sh"
rrpk_note() { printf '%s %s %s\n' "$@"; }
rrpk_scope_package() { return 0; }
rrpk_audio_package_selected() { return 0; }
dpkg-query() { printf 'install ok installed 1.0'; }
rrpk_compile_module() { make deb; }
RRPK_CFG_DEBUG_SYMBOLS=0 RRPK_SCOPE=all
rrpk_dependency_key='' WITH_SSTV=yes
mkdir -p deb src/sdk src/client
for mod in sdk client; do
    git -C "src/$mod" init -q
    git -C "src/$mod" config user.name CacheTest
    git -C "src/$mod" config user.email cache@example.invalid
    printf 'int initial;\n' > "src/$mod/code.c"
    git -C "src/$mod" add .
    git -C "src/$mod" commit -qm initial
done
key() { printf '%s\n' "$1" | sha256sum | awk '{print $1}'; }
DEB_BUILD_OPTIONS='parallel=4 noautodbgsym'
sdk_inputs=$(rrpk_build_inputs sdk '')
sdk_key=$(key "$sdk_inputs")
rrpk_dependency_key="/$sdk_key"
client_inputs=$(rrpk_build_inputs client '')
client_key=$(key "$client_inputs")
DEB_BUILD_OPTIONS='parallel=16 noautodbgsym'
[[ $(rrpk_build_inputs client '') == "$client_inputs" ]]
printf 'int changed;\n' >> src/client/code.c
git -C src/client add code.c
git -C src/client commit -qm change
[[ $(rrpk_build_inputs client '') != "$client_inputs" ]]
rrpk_dependency_key=''
[[ $(rrpk_build_inputs sdk '') == "$sdk_inputs" ]]
mkdir -p pkg/DEBIAN
cat > pkg/DEBIAN/control <<'EOF'
Package: rrpk-cache-fixture
Version: 1.0
Architecture: all
Maintainer: Cache Test <cache@example.invalid>
Description: incremental cache fixture
EOF
file=rrpk-cache-fixture_1.0_all.deb
dpkg-deb --build pkg "deb/$file" >/dev/null
rrpk_cache_store sdk "$sdk_key" "$sdk_inputs" "$file"
rrpk_cache_reuse sdk "$sdk_key" "$sdk_inputs"
[[ ${RRPK_REUSED_DEBS[0]} == "$file" ]]
# Scoped build pruned unrelated public artifact.
rm "deb/$file"
rrpk_cache_reuse sdk "$sdk_key" "$sdk_inputs"
[[ -f deb/$file ]]
printf tamper >> "deb/$file"
if rrpk_cache_reuse sdk "$sdk_key" "$sdk_inputs"; then exit 1; fi
rm "deb/$file"
rrpk_cache_reuse sdk "$sdk_key" "$sdk_inputs"
touch src/sdk/local.c
if rrpk_cache_reuse sdk "$sdk_key" "$sdk_inputs"; then exit 1; fi
rm src/sdk/local.c
dpkg-query() { printf 'install ok installed 2.0'; }
if rrpk_cache_reuse sdk "$sdk_key" "$sdk_inputs"; then exit 1; fi
# Public interface keys remain stable when a loadable patchbay implementation
# changes; headers and package ABI contracts must invalidate consumers.
mkdir -p src/librustyrig-patchbay/include/rrpb src/librustyrig-patchbay/debian \
         src/librustyrig-patchbay/blocks/timers
printf 'int rrpb_abi_v1;\\n' > src/librustyrig-patchbay/include/rrpb/abi.h
printf 'Source: librustyrig-patchbay\\n' > src/librustyrig-patchbay/debian/control
printf 'int timer_impl_v1;\\n' > src/librustyrig-patchbay/blocks/timers/module.c
# No optional pkgconfig files, .symbols, or .version are present. This must
# succeed under set -euo pipefail (a missing final .version once exited 1).
[[ -n "$api_key" && "$api_key" =~ ^[0-9a-f]{64}$ ]] || {
    echo "FAIL: missing optional patchbay metadata made interface fingerprint fail" >&2
    exit 1
}
api_key_missing_optional=$(rrpk_patchbay_interface_key) || {
    echo "FAIL: missing optional .version returned an error" >&2
    exit 1
}
[[ "$api_key_missing_optional" == "$api_key" ]] || exit 1
printf 'int timer_impl_v2;\\n' > src/librustyrig-patchbay/blocks/timers/module.c
[[ $(rrpk_patchbay_interface_key) == "$api_key" ]] || {
    echo "FAIL: module-only changes invalidated the patchbay interface" >&2
    exit 1
}
printf 'int rrpb_abi_v2;\\n' > src/librustyrig-patchbay/include/rrpb/abi.h
[[ $(rrpk_patchbay_interface_key) != "$api_key" ]] || {
    echo "FAIL: header changes did not invalidate the patchbay interface" >&2
    exit 1
}
api_key=$(rrpk_patchbay_interface_key)
printf 'Build-Depends: new-sdk\\n' >> src/librustyrig-patchbay/debian/control
[[ $(rrpk_patchbay_interface_key) != "$api_key" ]] || {
    echo "FAIL: package contract changes did not invalidate the interface" >&2
    exit 1
}
echo 'PASS: client-only revision, job independence, scoped artifact retention, corruption and installed-state checks'
