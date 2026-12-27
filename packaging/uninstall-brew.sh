#!/usr/bin/env bash
# Never remove ~/Library/Application Support/RustyRig or a user's rig data.
set -euo pipefail
command -v brew >/dev/null || { echo 'Homebrew not installed.' >&2; exit 2; }
mode=both
while (($#)); do
  case "$1" in
    --with-client) mode=client ;;
    --with-server) mode=server ;;
    --all) mode=both ;;
    *) echo "Unsupported macOS uninstall argument: $1" >&2; exit 2 ;;
  esac
  shift
done
for target in client server; do
  [[ "$mode" == both || "$mode" == "$target" ]] || continue
  if [[ -n $(brew list --versions "rustyrig-$target" 2>/dev/null) ]]; then
    brew uninstall "rustyrig-$target"
  else
    echo "rustyrig-$target is not installed."
  fi
done
