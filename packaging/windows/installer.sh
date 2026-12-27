#!/usr/bin/env bash
# Build NSIS from a validated native UCRT64 distribution stage.
# Works with Linux-hosted makensis or MSYS2 UCRT64 makensis.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
client="$root/src/rustyrig-client"
stage=${RRPK_WIN64_STAGE:-"$client/build/win64-stage"}
outfile=${RRPK_WIN64_INSTALLER:-"$root/dist/rustyrig-client-win64-unsigned.exe"}
[[ -d $client ]] || { echo 'Missing rustyrig-client: run ./toolkit fetch.' >&2; exit 2; }
command -v makensis >/dev/null || { echo 'NSIS not installed: run ./toolkit win64-deps.' >&2; exit 2; }
[[ -f $client/rrclient/win32/rrclient.nsi ]] || { echo 'Missing client NSIS installer source.' >&2; exit 2; }
# On native UCRT64, create a fresh runtime distribution from actual PE
# binaries and DLLs; Linux can package an already-staged distribution only.
if [[ ${MSYSTEM:-} == UCRT64 && ${RRPK_WIN64_USE_STAGE:-0} != 1 ]]; then
   bash "$client/tools/win64-stage.sh" "$stage"
fi
[[ -f $stage/.rustyrig-win64-stage && -s $stage/manifest.txt ]] || {
   echo 'No verified Win64 runtime stage. Build/stage in MSYS2 UCRT64 first and provide RRPK_WIN64_STAGE.' >&2
   exit 2
}
for file in bin/rrclient.exe bin/rrclient-gtk.dll bin/fwdsp.exe bin/libfwdspmgr.dll bin/librustyaxe-wasapi.dll; do
   [[ -s $stage/$file ]] || { echo "Missing staged Win64 component: $file" >&2; exit 2; }
done
# Verify native x64 PE images, not Linux ELF or a fake .exe filename.
objdump_tool=''
for command in x86_64-w64-mingw32-objdump objdump; do
   if command -v "$command" >/dev/null 2>&1; then objdump_tool=$command; break; fi
done
[[ -n $objdump_tool ]] || { echo 'Missing MinGW objdump: run ./toolkit win64-deps.' >&2; exit 2; }
for file in bin/rrclient.exe bin/rrclient-gtk.dll bin/fwdsp.exe; do
   "$objdump_tool" -f "$stage/$file" | grep -q 'pei-x86-64' || {
      echo "Not a native Win64 PE image: $stage/$file" >&2; exit 2;
   }
   if "$objdump_tool" -p "$stage/$file" | grep -qi 'DLL Name: msys-2.0.dll'; then
      echo "MSYS POSIX runtime dependency is not permitted: $file" >&2; exit 2
   fi
done
mkdir -p -- "$(dirname -- "$outfile")"
stage=$(cd -- "$stage" && pwd -P)
outdir=$(cd -- "$(dirname -- "$outfile")" && pwd -P)
outfile="$outdir/${outfile##*/}"
if [[ ${MSYSTEM:-} == UCRT64 ]]; then
   stage=$(cygpath -aw "$stage")
   outfile=$(cygpath -aw "$outfile")
fi
makensis -DSTAGE_DIR="$stage" -DOUTFILE="$outfile" "$client/rrclient/win32/rrclient.nsi"
[[ -s ${RRPK_WIN64_INSTALLER:-"$root/dist/rustyrig-client-win64-unsigned.exe"} ]] || {
   echo 'NSIS did not produce the requested installer.' >&2; exit 1
}
echo "Win64 NSIS installer: ${RRPK_WIN64_INSTALLER:-"$root/dist/rustyrig-client-win64-unsigned.exe"}"
