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
. "$root/scripts/source-git-safety.sh"
rrpk_quarantine_retired_source "$root" || exit $?
# Native staging may use a separate source directory; refuse an old checkout there.
if [[ -e "$src/rustyrig-fw" || -L "$src/rustyrig-fw" ]]; then
    echo "Retired rustyrig-fw checkout in $src; move it outside the source tree." >&2
    exit 1
fi
prefix="$work/prefix"
jobs=${RRPK_MACOS_JOBS:-2}
[[ "$jobs" =~ ^[0-9]+$ ]] && ((jobs>=1 && jobs<=64)) || { echo "Invalid RRPK_MACOS_JOBS: $jobs" >&2; exit 2; }
mkdir -p "$src" "$prefix"
command -v brew >/dev/null || { echo "Homebrew required. Install from https://brew.sh" >&2; exit 2; }
brew_root=$(brew --prefix)
export PATH="$brew_root/opt/make/libexec/gnubin:$brew_root/opt/coreutils/libexec/gnubin:$brew_root/bin:$PATH"
export PKG_CONFIG_PATH="$prefix/lib/pkgconfig:$(brew --prefix sqlite)/lib/pkgconfig:$(brew --prefix openssl@3)/lib/pkgconfig:$(brew --prefix ncurses)/lib/pkgconfig:$brew_root/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
export CPPFLAGS="-I$(brew --prefix openssl@3)/include -I$(brew --prefix libarchive)/include -I$(brew --prefix sqlite)/include -I$(brew --prefix argon2)/include ${CPPFLAGS:-}"
# Client Makefiles compile with CFLAGS rather than CPPFLAGS on Darwin.
export CFLAGS="-I$(brew --prefix openssl@3)/include -I$(brew --prefix libarchive)/include -I$(brew --prefix sqlite)/include ${CFLAGS:-}"
export LDFLAGS="-L$(brew --prefix openssl@3)/lib -L$(brew --prefix libarchive)/lib -L$(brew --prefix sqlite)/lib -L$(brew --prefix argon2)/lib -L$prefix/lib -Wl,-rpath,$prefix/lib ${LDFLAGS:-}"
export DYLD_LIBRARY_PATH="$prefix/lib:${DYLD_LIBRARY_PATH:-}"
command -v gmake >/dev/null
command -v ginstall >/dev/null
command -v pkg-config >/dev/null
# Fetch only missing repositories. Selected rrpk references can be provided
# via RRPK_MACOS_SOURCE_DIR: existing working trees are never reset here.
repos=(librustyaxe librrprotocol librustyrig rustyrig-client rustyrig-rrserver)
for repo in "${repos[@]}"; do
  if [[ ! -d "$src/$repo/.git" ]]; then
    git clone --depth 1 "https://github.com/PripyatAutomations/$repo.git" "$src/$repo"
  fi
done
common=(PREFIX="$prefix" LIBDIR="$prefix/lib" INCLUDEDIR="$prefix/include" CC=clang)
with_ui=false
with_gtk=false
with_curses=false
if [[ "$mode" != server ]]; then
  with_ui=true
  with_gtk=${RRPK_MACOS_WITH_GTK:-true}
  with_curses=true
fi
echo '=== Build shared RustyAxe, IRC and RustyScript (optional GTK3) ==='
axe_options=(WITH_UI="$with_ui" WITH_GTK="$with_gtk" WITH_CURSES="$with_curses"
             WITH_PULSE=false WITH_ALSA=false WITH_HTTP_CURL="${RRPK_MACOS_HTTP_CURL:-false}")
gmake -C "$src/librustyaxe" -j"$jobs" all "${common[@]}" "${axe_options[@]}"
gmake -C "$src/librustyaxe" install "${common[@]}" "${axe_options[@]}"
echo '=== Build shared protocol ==='
gmake -C "$src/librrprotocol" -j"$jobs" all "${common[@]}" WITH_RTP=false
gmake -C "$src/librrprotocol" install "${common[@]}" WITH_RTP=false
echo '=== Build shared graph and native fwdsp worker ==='
gmake -C "$src/librustyrig" -j"$jobs" all "${common[@]}"
gmake -C "$src/librustyrig" install "${common[@]}"
if [[ "$mode" == client || "$mode" == both ]]; then
  echo '=== Build macOS client ==='
  gmake -C "$src/rustyrig-client" -j"$jobs" PROFILE=darwin world "${common[@]}" USE_RTLSDR=false
fi
if [[ "$mode" == server || "$mode" == both ]]; then
  echo '=== Build macOS server ==='
  gmake -C "$src/rustyrig-rrserver" -j"$jobs" PROFILE=darwin world "${common[@]}" \
    WITH_HAMLIB="${RRPK_MACOS_WITH_HAMLIB:-no}" USE_GPSD=false USE_GPIO=false USE_RTLSDR=false
fi
echo "Build completed. Staged dependencies: $prefix"
echo "Source checkouts: $src"
