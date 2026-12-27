#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
. "$root/packaging/build-config.sh"
rrpk_config_load
mode=both
if ((RRPK_CFG_CLIENT && !RRPK_CFG_SERVER)); then mode=client
elif ((RRPK_CFG_SERVER && !RRPK_CFG_CLIENT)); then mode=server; fi
while (($#)); do
  case "$1" in
    --with-client) mode=client ;;
    --with-server) mode=server ;;
    --all) mode=both ;;
    *) echo "Unsupported macOS install argument: $1" >&2; exit 2 ;;
  esac
  shift
done
command -v brew >/dev/null || { echo 'Homebrew not installed.' >&2; exit 2; }
work=${RRPK_MACOS_WORK:-"$root/build/macos"}
source_dir=${RRPK_MACOS_SOURCE_DIR:-"$work/src"}
if [[ -z ${RRPK_MACOS_SOURCE_DIR:-} && -d "$root/src/librustyaxe/.git" ]]; then
  source_dir="$root/src"
fi
needs_build=0
for target in client server; do
  [[ "$mode" == both || "$mode" == "$target" ]] || continue
  case "$target" in client) exe=rrclient; source_repo=rustyrig-client ;;
    server) exe=rrserver; source_repo=rustyrig-rrserver ;; esac
  [[ -x "$source_dir/$source_repo/bin/$exe" ]] || needs_build=1
done
if ((needs_build)); then
  if [[ "$mode" == both ]]; then
    bash "$root/scripts/macos/toolkit-build.sh" --all
  else
    bash "$root/scripts/macos/toolkit-build.sh" "--with-$mode"
  fi
fi
bash "$root/scripts/macos/formula-local.sh" "$mode"
for target in client server; do
  if [[ "$mode" != both && "$mode" != "$target" ]]; then continue; fi
  formula="$work/homebrew/rustyrig-$target.rb"
  # Keep Homebrew in charge of the complete lifecycle, not manual file copies.
  HOMEBREW_NO_INSTALL_FROM_API=1 brew install --formula "$formula"
done
