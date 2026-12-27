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
    *) echo "Unsupported macOS reinstall argument: $1" >&2; exit 2 ;;
  esac
  shift
done
# Rebuild under a private staging directory; do not overwrite Cellar paths.
if [[ "$mode" == both ]]; then
  bash "$root/scripts/macos/toolkit-build.sh" --all
else
  bash "$root/scripts/macos/toolkit-build.sh" "--with-$mode"
fi
bash "$root/scripts/macos/formula-local.sh" "$mode"
work=${RRPK_MACOS_WORK:-"$root/build/macos"}
for target in client server; do
  [[ "$mode" == both || "$mode" == "$target" ]] || continue
  formula="$work/homebrew/rustyrig-$target.rb"
  if [[ -n $(brew list --versions "rustyrig-$target" 2>/dev/null) ]]; then
    HOMEBREW_NO_INSTALL_FROM_API=1 brew reinstall --formula "$formula"
  else
    HOMEBREW_NO_INSTALL_FROM_API=1 brew install --formula "$formula"
  fi
done
