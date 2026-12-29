#!/usr/bin/env bash
# Install Fedora RPM build dependencies for selected rrpk modules only.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
. packaging/build-config.sh
rrpk_config_load
list=0
for arg in "$@"; do
  case "$arg" in
    --list|--list-missing|--dry-run) list=1 ;;
    --all|--with-server|--with-client|-j*|-l*) ;;
    *) echo "Unsupported RPM dependency option: $arg" >&2; exit 2 ;;
  esac
done
deps=(bash gcc gcc-c++ make git ca-certificates coreutils findutils
      rpm-build rpmdevtools pkgconf-pkg-config glib2-devel openssl-devel
      wslay-devel libargon2-devel sqlite-devel libbsd-devel
      gstreamer1-devel gstreamer1-plugins-base-devel ncurses-devel
      libcurl-devel opus-devel flac-devel libogg-devel libvorbis-devel)
if ((RRPK_CFG_LV2DSP)); then deps+=(lilv-devel lv2-devel); fi
if ((RRPK_CFG_CLIENT && RRPK_CFG_CLIENT_GTK)); then deps+=(gtk3-devel); fi
if ((RRPK_CFG_PULSE)); then deps+=(pulseaudio-libs-devel); fi
if ((RRPK_CFG_ALSA)); then deps+=(alsa-lib-devel); fi
if ((RRPK_CFG_SERVER && RRPK_CFG_SERVER_HAMLIB)); then deps+=(hamlib-devel); fi
if ((list)); then printf '%s\n' "${deps[@]}"; exit 0; fi
command -v dnf >/dev/null || { echo "RPM build dependency installer needs DNF." >&2; exit 2; }
if ((EUID == 0)); then
  dnf install -y --setopt=install_weak_deps=False "${deps[@]}"
elif command -v sudo >/dev/null; then
  sudo dnf install -y --setopt=install_weak_deps=False "${deps[@]}"
else
  echo 'Install the listed Fedora SDKs as root and retry.' >&2
  exit 2
fi
