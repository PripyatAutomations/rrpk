#!/usr/bin/env bash
# Host toolchains only. Cross-compiling the UCRT64 GTK/GStreamer dependency
# closure is a separate porting task; installing MinGW does not provide it.
set -euo pipefail
if [[ ${MSYSTEM:-} == UCRT64 ]]; then
   root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
   if [[ ! -d $root/src/rustyrig-client ]]; then
      echo 'Fetch rustyrig-client first: ./toolkit fetch' >&2
      exit 2
   fi
   exec bash "$root/src/rustyrig-client/rrclient/win32/install-deps.sh"
fi
if [[ $(uname -s) != Linux || ! -f /etc/debian_version ]]; then
   echo 'win64-deps currently supports Debian/Devuan/Ubuntu hosts or MSYS2 UCRT64.' >&2
   exit 2
fi
packages=(mingw-w64 gcc-mingw-w64-x86-64 g++-mingw-w64-x86-64
          binutils-mingw-w64-x86-64 nsis pkg-config make git cmake meson ninja-build
          autoconf automake libtool)
echo 'Installing Linux-host MinGW-w64 and NSIS tools.'
echo 'NOTE: these are host tools, not the native UCRT64 GTK/GStreamer SDK.'
if (( EUID == 0 )); then
   apt-get update
   exec apt-get install -- "${packages[@]}"
fi
command -v sudo >/dev/null || { echo 'sudo is required for package installation' >&2; exit 2; }
sudo apt-get update
exec sudo apt-get install -- "${packages[@]}"
