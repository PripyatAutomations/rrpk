#!/usr/bin/env bash
# Investigate a genuinely native (UCRT64) libbsd, not the MSYS POSIX package.
# Run in the experimental Windows CI before building librustyaxe.
set -euo pipefail
[[ ${MSYSTEM:-} == UCRT64 ]] || { echo 'libbsd: UCRT64 required' >&2; exit 2; }
export PATH="/ucrt64/bin:$PATH"
export PKG_CONFIG_LIBDIR='/ucrt64/lib/pkgconfig:/ucrt64/share/pkgconfig'
version=0.12.2
archive="libbsd-$version.tar.xz"
src="src/windows-deps/libbsd-$version"
mkdir -p src/windows-deps logs/windows
if [[ ! -f src/windows-deps/$archive ]]; then
    curl -fL --retry 2 --output "src/windows-deps/$archive" \
        "https://libbsd.freedesktop.org/releases/$archive"
fi
# Pin the upstream archive digest as well as its version.
echo 'b88cc9163d0c652aaf39a99991d974ddba1c3a9711db8f1b5838af2a14731014  src/windows-deps/libbsd-0.12.2.tar.xz' | sha256sum -c -
if [[ ! -d $src ]]; then
    tar -C src/windows-deps -xf "src/windows-deps/$archive"
fi
echo "Trying native UCRT64 libbsd $version (not /usr/lib/libbsd)."
# Static-only avoids introducing a new DLL in the client installer.
# Upstream may not support MinGW: retain the configure/build log as evidence.
(
    cd "$src"
    # Upstream recognizes mingw but leaves all ABI switches "unknown",
    # making LIBBSD_SELECT_API/ABI abort even for the portable strl* API.
    # Build a minimal, explicit native Windows ABI instead of borrowing
    # the GNU/Linux API set (which assumes POSIX calls unavailable on Win32).
    python3 - <<'PY'
import pathlib
import re
# Patch the *shipped*, release-generated configure script directly.
# Regenerating it with MSYS2 Autoconf currently produces a malformed
# AC_CHECK_HEADERS expansion (syntax error at as_ac_Header).
# The upstream release archive already includes a working configure.
generated = pathlib.Path("configure")
script = generated.read_text()
anchor = "    is_windows=yes\n"
if script.count(anchor) != 1:
    raise SystemExit("Unexpected release-generated MinGW branch in configure")
# ABI names are expanded by upstream M4 macros into the *generated* script.
# Parsing only configure.ac misses arc4random and other selectors.
switches = sorted(set(re.findall(r"\babi_[a-z][a-z0-9_]*\b", script)))
apis = sorted(set(re.findall(r"\bapi_[a-z][a-z0-9_]*\b", script)))
if "abi_arc4random" not in switches or "abi_strl" not in switches:
    raise SystemExit("Expected libbsd ABI selectors are missing")
assignments = "\n".join(
    "    " + name + ("=yes" if name == "abi_strl" else "=no")
    for name in switches + apis
)
script = script.replace(anchor, anchor + assignments + "\n", 1)
generated.write_text(script)
PY
    bash -n ./configure
    ./configure --host=x86_64-w64-mingw32 --prefix=/ucrt64 \
        --disable-shared --enable-static
    make -j2
    make install
) > logs/windows/libbsd.log 2>&1 || {
    echo 'Native libbsd source build failed; see logs/windows/libbsd.log.' >&2
    tail -n 65 logs/windows/libbsd.log >&2
    exit 1
}
[[ -f /ucrt64/include/bsd/string.h && -f /ucrt64/lib/libbsd.a ]] || {
    echo 'Native libbsd build produced no headers/static library in /ucrt64.' >&2
    exit 1
}
if grep -qi 'msys-2.0.dll' logs/windows/libbsd.log; then
    echo 'Native libbsd build unexpectedly references the MSYS runtime.' >&2
    exit 1
fi
echo 'Native UCRT64 libbsd headers and static library built.'
