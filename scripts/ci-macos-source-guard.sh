#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Cheap source-only Darwin guard, before allocating a macOS build runner.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
fail=0
while IFS= read -r -d '' file; do
  while IFS= read -r line; do
    # These two definitions are platform guarded, not Darwin calls.
    case "$file:$line" in
      *rustyrig-rrserver/rrserver/password.hash.c:*'explicit_bzero(buffer, length);'*) continue ;;
      *rustyrig-client/rrclient/tui.win32.c:*'void explicit_bzero(void *bytes, size_t length) {'*) continue ;;
    esac
    echo "Darwin-incompatible explicit_bzero call: $file: $line" >&2
    fail=1
  done < <(grep -nE '(^|[^[:alnum:]_])explicit_bzero[[:space:]]*[(]' "$file" || true)
done < <(find src/librustyaxe src/librrprotocol src/librustyrig src/rustyrig-client src/rustyrig-rrserver -type f \
    \( -name '*.c' -o -name '*.h' -o -name '*.m' -o -name '*.mm' \) -print0)
if (( fail )); then
  echo 'Source portability audit FAILED before macOS compilation.' >&2
  exit 1
fi
echo 'Source portability audit: no unguarded explicit_bzero calls.'
