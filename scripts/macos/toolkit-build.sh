#!/usr/bin/env bash
# Common native macOS build plan for ./toolkit build/install/reinstall.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
. "$root/packaging/build-config.sh"
rrpk_config_load
rrpk_config_require_buildable
[[ $(uname -s) == Darwin ]] || { echo 'Native macOS builder requires Darwin.' >&2; exit 2; }
client=$RRPK_CFG_CLIENT
server=$RRPK_CFG_SERVER
jobs=${RRPK_MACOS_JOBS:-4}
while (($#)); do
   case "$1" in
      -j[0-9]*) jobs=${1#-j};;
      --jobs=*) jobs=${1#*=};;
      -j|--jobs) shift; jobs=${1:-};;
      --with-client) client=1; server=0;;
      --with-server) client=0; server=1;;
      --all) client=1; server=1;;
      -l|--load-average) ;; # GNU Make without -l already has no load throttle
      *) echo "Unsupported Darwin build argument: $1" >&2; exit 2;;
   esac
   shift
done
case "$jobs" in ''|*[!0-9]*) echo "Invalid -j value: $jobs" >&2; exit 2;; esac
((jobs>=1 && jobs<=64)) || { echo 'Build jobs must be 1-64' >&2; exit 2; }
mode=both
if ((client && !server)); then mode=client
elif ((!client && server)); then mode=server
elif ((!client && !server)); then echo 'No client/server target selected.' >&2; exit 2
fi
if ((RRPK_CFG_BRIDGE || RRPK_CFG_MODEMS_GPL3 || RRPK_CFG_CALLSIGN)); then
   echo 'Native macOS builder does not yet build rrbridge/GPL3 modem/callsign workers.' >&2
   echo 'Deselect those add-ons rather than silently producing an incomplete package.' >&2
   exit 2
fi
if ((RRPK_CFG_PULSE || RRPK_CFG_ALSA)); then
   echo 'Darwin uses the native CoreAudio module. Deselect Pulse/ALSA.' >&2; exit 2
fi
if ((RRPK_CFG_SERVER_GPIO || RRPK_CFG_SERVER_GPSD || RRPK_CFG_SERVER_UDEV ||
      RRPK_CFG_SERVER_RTLSDR || RRPK_CFG_CLIENT_RTLSDR)); then
   echo 'A selected Linux device module has not been ported to macOS.' >&2; exit 2
fi
# The initial native port is deliberately limited to standalone C workers.
# Reject unsupported selections instead of producing silently missing decoders.
if ((RRPK_CFG_MODEMS)); then
   unsupported=(FT8 FT4 APRS MULTIMON SSTV FMLINK ACARS MODEM73 MERCURY DATA2G)
   for name in "${unsupported[@]}"; do
      key="RRPK_CFG_MODEM_$name"
      if (("${!key}")); then
         echo "macOS modem $name is not yet built by the native worker target; deselect it in menuconfig." >&2
         exit 2
      fi
   done
   workers=()
   for name in CW RTTY HELL MFSK NAVTEX THOR TIME WEFAX; do
      key="RRPK_CFG_MODEM_$name"
      if (("${!key}")); then workers+=("${name,,}"); fi
   done
   (("${#workers[@]}" > 0)) || {
      echo 'No supported macOS modem workers selected.' >&2; exit 2;
   }
   export RRPK_MACOS_WITH_MODEMS=1
   export RRPK_MACOS_MODEM_WORKERS="${workers[*]}"
fi
export RRPK_MACOS_JOBS=$jobs
export RRPK_MACOS_WITH_GTK=$([[ $RRPK_CFG_CLIENT_GTK == 1 ]] && echo true || echo false)
export RRPK_MACOS_WITH_HAMLIB=$([[ $RRPK_CFG_SERVER_HAMLIB == 1 ]] && echo yes || echo no)
export RRPK_MACOS_HTTP_CURL=$([[ $RRPK_CFG_HTTP_CURL == 1 ]] && echo true || echo false)
# Prefer rrpk's selected source checkouts and their refs; keep checkout writes
# scoped to the normal fetch command and never update an existing tree here.
if [[ -d "$root/src/librustyaxe/.git" && -d "$root/src/librrprotocol/.git" ]]; then
   export RRPK_MACOS_SOURCE_DIR="$root/src"
fi
exec bash "$root/scripts/macos/build-native.sh" "$mode"
