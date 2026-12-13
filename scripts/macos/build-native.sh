#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Experimental, unprivileged Darwin source build for client and/or server.
set -euo pipefail

if [[ $(uname -s) != Darwin ]]; then
  echo 'This builder requires native macOS (Darwin).' >&2
  exit 2
fi
mode=${1:-both}
case "$mode" in client|server|both) ;; *) echo "Usage: $0 [client|server|both]" >&2; exit 2;; esac
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
work=${RRPK_MACOS_WORK:-"$root/build/macos"}
src=${RRPK_MACOS_SOURCE_DIR:-"$work/src"}
prefix="$work/prefix"
jobs=${RRPK_MACOS_JOBS:-2}
mkdir -p "$src" "$prefix"
brew_root=$(brew --prefix)
export PATH="$brew_root/opt/make/libexec/gnubin:$brew_root/opt/coreutils/libexec/gnubin:$brew_root/bin:$PATH"
export PKG_CONFIG_PATH="$prefix/lib/pkgconfig:$(brew --prefix openssl@3)/lib/pkgconfig:$(brew --prefix ncurses)/lib/pkgconfig:$brew_root/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
export CPPFLAGS="-I$(brew --prefix argon2)/include ${CPPFLAGS:-}"
export LDFLAGS="-L$(brew --prefix argon2)/lib -L$prefix/lib -Wl,-rpath,$prefix/lib ${LDFLAGS:-}"
export DYLD_LIBRARY_PATH="$prefix/lib:${DYLD_LIBRARY_PATH:-}"
command -v gmake >/dev/null
command -v ginstall >/dev/null
command -v pkg-config >/dev/null
# Fetch only missing repositories: never overwrite a user's checkout.
repos=(librustyaxe librrprotocol librustyrig rustyrig-client rustyrig-rrserver)
if [[ ${RRPK_MACOS_WITH_MODEMS:-0} == 1 ]]; then repos+=(rustyrig-modems); fi
for repo in "${repos[@]}"; do
  if [[ ! -d "$src/$repo/.git" ]]; then
    git clone --depth 1 "https://github.com/PripyatAutomations/$repo.git" "$src/$repo"
  fi
done
common=(PREFIX="$prefix" LIBDIR="$prefix/lib" INCLUDEDIR="$prefix/include" CC=clang)
with_ui=false
with_gtk=false
with_curses=false
if [[ "$mode" != server ]]; then with_ui=true; with_gtk=true; with_curses=true; fi
echo '=== Build shared RustyAxe, IRC and RustyScript (optional GTK3) ==='
axe_options=(WITH_UI="$with_ui" WITH_GTK="$with_gtk" WITH_CURSES="$with_curses"
             WITH_PULSE=false WITH_ALSA=false WITH_HTTP_CURL=false)
gmake -C "$src/librustyaxe" -j"$jobs" all "${common[@]}" "${axe_options[@]}"
gmake -C "$src/librustyaxe" install "${common[@]}" "${axe_options[@]}"
echo '=== Build shared protocol ==='
gmake -C "$src/librrprotocol" -j"$jobs" all "${common[@]}" WITH_RTP=false
gmake -C "$src/librrprotocol" install "${common[@]}" WITH_RTP=false
echo '=== Build shared graph and native fwdsp worker ==='
gmake -C "$src/librustyrig" -j"$jobs" all "${common[@]}"
gmake -C "$src/librustyrig" install "${common[@]}"
if [[ ${RRPK_MACOS_WITH_MODEMS:-0} == 1 ]]; then
  echo '=== Build and stage native macOS C modem workers ==='
  gmake -C "$src/rustyrig-modems" -j"$jobs" macos \
    MACOS_WORKERS="$RRPK_MACOS_MODEM_WORKERS" CC=clang
  gmake -C "$src/rustyrig-modems" macos-install \
    MACOS_WORKERS="$RRPK_MACOS_MODEM_WORKERS" PREFIX="$prefix" CC=clang
  echo "Modems staged at $prefix/libexec/rustyrig/modems"
  echo "Set RR_MODEM_WORKER_DIR=$prefix/libexec/rustyrig/modems when running the unstaged client."
fi
if [[ "$mode" == client || "$mode" == both ]]; then
  echo '=== Build macOS client ==='
  gmake -C "$src/rustyrig-client" -j"$jobs" PROFILE=darwin world "${common[@]}" USE_RTLSDR=false
fi
if [[ "$mode" == server || "$mode" == both ]]; then
  echo '=== Build macOS server ==='
  gmake -C "$src/rustyrig-rrserver" -j"$jobs" PROFILE=darwin world "${common[@]}" \
    WITH_HAMLIB=no USE_GPSD=false USE_GPIO=false USE_RTLSDR=false
fi
echo "Build completed. Staged dependencies: $prefix"
echo "Source checkouts: $src"
