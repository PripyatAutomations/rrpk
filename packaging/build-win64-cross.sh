#!/usr/bin/env bash
# Native Windows builds use the maintained MSYS2 UCRT64 dependency closure.
# Linux MinGW-w64 is supported for host tooling / installer packaging, but
# RustyRig's complete Windows GTK/GStreamer UCRT64 dependency graph has not
# yet been cross-built as PE libraries on Linux.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
if [[ ${MSYSTEM:-} == UCRT64 ]]; then
   exec bash "$root/packaging/windows/build-client.sh" "$@"
fi
cat >&2 <<'EOF'
Linux-hosted RustyRig Win64 source cross-compilation is not implemented yet.
The GitHub Windows builder uses windows-2022 + MSYS2 UCRT64, not Linux.
Available today:
  ./toolkit win64-deps       Install Linux MinGW-w64 + NSIS tooling
  ./toolkit win64-installer  Package an existing verified UCRT64 runtime stage
To compile the native Win64 executable:
  MSYS2 UCRT64: ./toolkit win64-build
Missing work: cross-compiled UCRT64 GTK3/GStreamer and RustyRig shared DLLs.
No Linux output has been passed off as a native Windows binary.
EOF
exit 2
