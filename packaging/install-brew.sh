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
bash "$root/scripts/macos/formula-local.sh" "$mode"
work=${RRPK_MACOS_WORK:-"$root/build/macos"}
for target in client server; do
  if [[ "$mode" != both && "$mode" != "$target" ]]; then continue; fi
  formula="$work/homebrew/rustyrig-$target.rb"
  # Keep Homebrew in charge of the complete lifecycle, not manual file copies.
  HOMEBREW_NO_INSTALL_FROM_API=1 brew install --formula "$formula"
done
