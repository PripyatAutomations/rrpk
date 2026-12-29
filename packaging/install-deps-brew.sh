#!/usr/bin/env bash
# macOS build dependencies are managed entirely by Homebrew (never sudo).
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
. "$root/packaging/build-config.sh"
rrpk_config_load
if [[ $(uname -s) != Darwin && ${RRPK_PACKAGE_FAMILY:-} != brew ]]; then
   echo 'Homebrew dependencies require macOS.' >&2
   exit 2
fi
command -v brew >/dev/null || { echo 'Install Homebrew from https://brew.sh first.' >&2; exit 2; }
mode=${1:-}
case "$mode" in
   --list|--dry-run|--list-missing|'') ;;
   *) echo "Usage: ./toolkit deps-list, or ./install-deps.sh [--list|--list-missing]" >&2; exit 2 ;;
esac
# Avoid 'brew install' for disabled platform modules. Apple CoreAudio is
# built from SDK frameworks, not an extra Homebrew sound driver.
deps=(make coreutils pkgconf glib openssl@3 wslay argon2 sqlite
      ncurses gstreamer gst-plugins-base gst-plugins-good opus flac)
if ((RRPK_CFG_LV2DSP)); then deps+=(lilv lv2); fi
if ((RRPK_CFG_CLIENT)); then
   ((RRPK_CFG_CLIENT_GTK)) && deps+=(gtk+3)
fi
((RRPK_CFG_SERVER_HAMLIB)) && deps+=(hamlib)
((RRPK_CFG_HTTP_CURL)) && deps+=(curl)
if ((RRPK_CFG_SERVER_GPIO)); then
   echo 'libgpiod/GPIO has no native macOS backend yet. Deselect SERVER_GPIO.' >&2
   exit 2
fi
if ((RRPK_CFG_SERVER_GPSD || RRPK_CFG_SERVER_UDEV ||
      RRPK_CFG_SERVER_RTLSDR || RRPK_CFG_CLIENT_RTLSDR)); then
   echo 'A selected Linux device backend has not been ported to macOS. Deselect GPSD/UDEV/RTLSDR.' >&2
   exit 2
fi
missing=()
for dep in "${deps[@]}"; do
   if [[ "$mode" == --list || "$mode" == --dry-run ]] ||
      ! brew list --versions "$dep" >/dev/null 2>&1; then
      missing+=("$dep")
   fi
done
if [[ "$mode" == --list || "$mode" == --dry-run || "$mode" == --list-missing ]]; then
   printf '%s\n' "${missing[@]}"
   exit 0
fi
if (("${#missing[@]}")); then
   echo 'Installing selected native SDKs via Homebrew (no sudo):'
   printf '  %s\n' "${missing[@]}"
   brew install "${missing[@]}"
else
   echo 'Selected Homebrew build dependencies are already installed.'
fi
