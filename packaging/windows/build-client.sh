#!/usr/bin/env bash
# Native UCRT64 client bootstrap. Do not silently substitute a Unix binary.
set -euo pipefail
[[ ${MSYSTEM:-} == UCRT64 ]] || { echo 'ERROR: use MSYS2 UCRT64' >&2; exit 2; }
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$root"
# Never use a leftover historical checkout, even on direct or no-update builds.
if [[ -e src/rustyrig-fw || -L src/rustyrig-fw ]]; then
    . scripts/source-git-safety.sh
    rrpk_quarantine_retired_source || exit $?
fi
mkdir -p logs/windows src
export PATH="/ucrt64/bin:$PATH"
export PKG_CONFIG_PATH="/ucrt64/lib/pkgconfig:/ucrt64/share/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export PKG_CONFIG_LIBDIR="/ucrt64/lib/pkgconfig:/ucrt64/share/pkgconfig"
export CC=gcc
# Neither Linux SONAMEs nor MSYS runtime imports count as native Win64 output.
for tool in git make gcc pkg-config objdump; do
    command -v "$tool" >/dev/null || { echo "Missing UCRT64 build tool: $tool" >&2; exit 2; }
done
for module in librustyaxe librrprotocol librustyrig rustyrig-client rustyrig-rrbridge rustyrig-modems; do
    if [[ ! -d src/$module/.git ]]; then
        git clone --depth 1 "https://github.com/PripyatAutomations/$module.git" "src/$module"
    fi
done
if [[ -n ${RRPK_RELEASE_COLLECTION:-} ]]; then
  for module in librustyaxe librrprotocol librustyrig rustyrig-client rustyrig-rrbridge rustyrig-modems; do
    bash scripts/ci-pin-source.sh "$module"
  done
fi
# Record exactly which moving upstream revisions were used by this run.
# These files are retained in the workflow artifact when the port fails.
: > logs/windows/source-revisions.txt
for module in librustyaxe librrprotocol librustyrig rustyrig-client rustyrig-rrbridge; do
    printf '%s %s\n' "$module" "$(git -C "src/$module" rev-parse HEAD)" \
        | tee -a logs/windows/source-revisions.txt
done
printf 'MSYSTEM=%s\nCC=%s\nTARGET=%s\n' "$MSYSTEM" "$CC" "$(gcc -dumpmachine)" \
    > logs/windows/toolchain.txt
if [[ "$(gcc -dumpmachine)" != x86_64-w64-mingw32 ]]; then
    echo 'ERROR: compiler is not the native 64-bit MinGW toolchain' >&2
    exit 2
fi
# Build BSD string APIs from source using the native MinGW compiler.
# Do not use MSYS2's /usr/lib/libbsd (which links to msys-2.0.dll).
bash packaging/windows/build-libbsd.sh
# Build in dependency order. Collect all independent portability compiler
# failures in the per-module log so each Windows CI iteration is useful.
# GNU make -k still exits nonzero when any object or target fails.
for module in librustyaxe librrprotocol librustyrig rustyrig-client; do
    echo "== UCRT64 compiling $module =="
    if [[ $module == librustyaxe ]]; then
        args=(WITH_UI=true WITH_CURSES=false WITH_GTK=true WITH_ALSA=false WITH_PULSE=false)
    elif [[ $module == rustyrig-client ]]; then
        # GStreamer runs in the separate fwdsp worker, not the GTK client.
        args=(USE_GTK=true USE_GSTREAMER=false USE_ASAN=false)
    else
        args=()
    fi
    if ! (cd "src/$module" && make -k -j2 "${args[@]}") 2>&1 | tee "logs/windows/$module.log"; then
        echo "ERROR: $module did not compile for UCRT64; see logs/windows/$module.log" >&2
        exit 1
    fi
    if [[ $module != rustyrig-client ]]; then
        (cd "src/$module" && make "${args[@]}" install) 2>&1 | tee -a "logs/windows/$module.log"
    fi
    if [[ $module == librustyaxe ]]; then
        # Exercise the actual Windows CreateProcess/UCRT fd-3 mapping used
        # by fwdsp before compiling the rest of the audio stack.
        gcc -std=gnu11 -Wall -Wextra -Werror \
            src/librustyaxe/tests/subproc.win32.c \
            -o logs/windows/test-subproc-win64.exe \
            $(pkg-config --cflags --libs glib-2.0 librustyaxe)
        timeout 20s logs/windows/test-subproc-win64.exe \
            2>&1 | tee -a logs/windows/librustyaxe.log
    fi
done
# Build native network-only rrbridge in the same UCRT64 runtime.
# No USB driver, rrsdr, or RTL-SDR runtime dependencies are installed.
echo "== UCRT64 compiling rustyrig-rrbridge (network transports) =="
if ! (cd src/rustyrig-rrbridge && make -k -j2 USE_RTLSDR=false) 2>&1 | tee logs/windows/rustyrig-rrbridge.log; then
    echo "ERROR: rrbridge portability failed; see logs/windows/rustyrig-rrbridge.log" >&2
    exit 1
fi
test -f src/rustyrig-rrbridge/bin/rrbridge.exe
objdump -f src/rustyrig-rrbridge/bin/rrbridge.exe | grep -q 'pei-x86-64'
# Native RX-only modem decoders. GPL3/external proprietary-source workers
# are deliberately excluded; Windows worker IPC uses UCRT fd0-5 mapping.
echo "== UCRT64 compiling rustyrig-modems (native RX workers) =="
if ! (cd src/rustyrig-modems && make win64) 2>&1 | tee logs/windows/rustyrig-modems.log; then
    echo "ERROR: Windows modem workers failed to compile" >&2
    exit 1
fi
for modem in cw rtty hell mfsk navtex thor time wefax ft8 ft4; do
    worker="src/rustyrig-modems/rrmodem-$modem.exe"
    test -s "$worker"
    objdump -f "$worker" | grep -q 'pei-x86-64'
    if objdump -p "$worker" | grep -qi 'DLL Name: msys-2.0.dll'; then
        echo "ERROR: $worker imports MSYS POSIX runtime" >&2; exit 1
    fi
done
# Exercise a REAL native worker spawn and its CRT fd0..fd5 IPC.
# The test fails if the process exits, loses fd4 or cannot consume PCM.
gcc -std=gnu11 -Wall -Wextra -o logs/windows/test-modem-win64.exe \
    src/rustyrig-modems/tests/win32_worker.c \
    -L/ucrt64/lib -lfwdspmgr -lrustyaxe -lrrprotocol \
    $(pkg-config --cflags --libs glib-2.0)
timeout 20s logs/windows/test-modem-win64.exe \
    src/rustyrig-modems/rrmodem-cw.exe 2>&1 | tee -a logs/windows/rustyrig-modems.log
# The bridge is built and packaged independently of enabling client-side
# local SDRs: local bridge IPC needs an explicit native Windows supervisor.
# The actual application, not a placeholder PE sample, must exist.
exe=src/rustyrig-client/bin/rrclient.exe
[[ -f $exe ]] || { echo "ERROR: no native rrclient.exe was produced" >&2; exit 1; }
objdump -f "$exe" | grep -q 'pei-x86-64' || { echo 'ERROR: rrclient.exe is not x64 PE' >&2; exit 1; }
if objdump -p "$exe" | grep -qi 'DLL Name: msys-2.0.dll'; then
    echo 'ERROR: rrclient.exe imports the MSYS POSIX runtime' >&2; exit 1
fi
worker=src/librustyrig/fwdsp.exe
[[ -f $worker ]] || { echo "ERROR: native GStreamer fwdsp.exe not built" >&2; exit 1; }
objdump -f "$worker" | grep -q 'pei-x86-64' || { echo 'ERROR: fwdsp.exe is not x64 PE' >&2; exit 1; }
if objdump -p "$worker" | grep -qi 'DLL Name: msys-2.0.dll'; then
    echo 'ERROR: fwdsp.exe imports the MSYS POSIX runtime' >&2; exit 1
fi
gtk=src/rustyrig-client/bin/rrclient-gtk.dll
test -s "$gtk"
for binary in "$exe" "$gtk" /ucrt64/bin/librustyrig.dll /ucrt64/bin/libfwdspmgr.dll; do
    imports=$(objdump -p "$binary")
    if grep -Eiq 'DLL Name: libgst[^[:space:]]*\.dll' <<<"$imports"; then
        echo "ERROR: $binary imports GStreamer directly; only fwdsp may host it" >&2
        exit 1
    fi
done
echo 'PASS: client, GTK and shared manager do not directly import GStreamer'
timeout 30s "$worker" --catalog-json > logs/windows/fwdsp-catalog.json
printf '%s' 'fakesrc name=src ! tee name=t t. ! queue name=q1 ! fakesink name=s1 t. ! queue name=q2 ! fakesink name=s2' | timeout 30s "$worker" --parse-pipeline-json > logs/windows/fwdsp-pipeline.json
python - <<'PY'
import json
with open("logs/windows/fwdsp-catalog.json", encoding="utf-8") as file:
    catalog = json.load(file)
assert catalog["schema"] == 1
factories = {entry["name"]: entry for entry in catalog["factories"]}
for name in ("appsrc", "appsink", "tee", "opusenc", "opusdec"):
    assert name in factories, f"Missing fwdsp factory: {name}"
assert any(p["name"] == "src_%u" and p["presence"] == "request"
           and p["direction"] == "out" and p["pcm"] for p in factories["tee"]["pads"])
print("PASS: native Windows fwdsp JSON factory and request-pad inventory")
with open("logs/windows/fwdsp-pipeline.json", encoding="utf-8") as file:
    pipeline = json.load(file)
assert pipeline["schema"] == 1 and pipeline["node_count"] == 6 and pipeline["link_count"] == 5
tee = next(i for i, node in enumerate(pipeline["nodes"]) if node["factory"] == "tee")
pads = [link["src_pad"] for link in pipeline["links"] if link["src"] == tee]
assert len(pads) == 2 and len(set(pads)) == 2 and all("%" not in pad for pad in pads)
print("PASS: native Windows fwdsp pipeline graph with distinct concrete tee pads")
PY
if printf '%s' 'rr-nonexistent-factory ! fakesink' | timeout 30s "$worker" --parse-pipeline-json > /dev/null; then
    echo "ERROR: fwdsp accepted an invalid pipeline" >&2
    exit 1
fi
echo "Native UCRT64 client executable verified: $exe"
echo "Native UCRT64 audio worker verified: $worker"
# Prove the packaged GStreamer runtime actually registers the elements
# required by native microphone, speaker and Opus transport pipelines.
# gst-inspect does not require a sound device on the CI runner.
for element in autoaudiosrc autoaudiosink appsrc appsink opusenc opusdec; do
    if ! gst-inspect-1.0 "$element" >/dev/null 2>&1; then
        echo "ERROR: native GStreamer element $element is unavailable in UCRT64" >&2
        exit 1
    fi
done
echo "PASS: native Windows audio source/sink and Opus GStreamer elements registered"
