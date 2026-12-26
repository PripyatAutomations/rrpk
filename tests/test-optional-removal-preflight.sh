#!/usr/bin/env bash
# Regression: one reviewed optional cleanup, with zero unplanned removals.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin"
cat > "$tmp/bin/dpkg-query" <<'MOCK'
#!/bin/bash
printf '%s\t%s\n' \
  'librustyaxe-http-curl' 'install ok installed' \
  'librustyrig1-dbgsym' 'install ok installed' \
  'rustyrig-server-gpiod' 'install ok installed' \
  'rustyrig-client' 'install ok installed' \
  'coreutils' 'install ok installed'
MOCK
cat > "$tmp/bin/apt-get" <<'MOCK'
#!/bin/bash
printf '%s\n' "$*" >> "$RRPK_TEST_LOG"
case " $* " in
  *" --simulate "*)
    printf 'Remv librustyaxe-http-curl [1.2.0]\n'
    printf 'Remv librustyrig1-dbgsym [1.2.0]\n'
    printf 'Remv rustyrig-server-gpiod [1.2.0]\n'
    if [[ ${RRPK_EXTRA_REMOVAL:-0} == 1 ]]; then
       printf 'Remv rustyrig-client [1.2.0]\n'
    fi ;;
esac
MOCK
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" RRPK_TEST_LOG="$tmp/log"
export RRPK_CONFIRM_OPTIONAL_REMOVALS=1
export RRPK_CFG_DEBUG_SYMBOLS=0 RRPK_CFG_HTTP_CURL=0 RRPK_CFG_SERVER_GPIO=0
export RRPK_CFG_SERVER_GPSD=1 RRPK_CFG_SERVER_HAMLIB=1 RRPK_CFG_SERVER_HTTP=1
rrpk_scope_package() { return 0; }
rrpk_as_root() { "$@"; }
source "$root/packaging/optional-removals.sh"
rrpk_optional_removal_preflight
[[ ${RRPK_REMOVALS_PREFLIGHT_DONE:-0} == 1 ]]
[[ $(grep -c -- '--simulate remove' "$RRPK_TEST_LOG") == 2 ]]
[[ $(grep -c -- 'remove -y' "$RRPK_TEST_LOG") == 1 ]]
if rrpk_optional_removal_confirm test rustyrig-server-hamlib 2>/dev/null; then
   echo "Unexpected second removal prompt allowed" >&2
   exit 1
fi
: > "$RRPK_TEST_LOG"
unset RRPK_REMOVALS_PREFLIGHT_DONE
export RRPK_EXTRA_REMOVAL=1
if rrpk_optional_removal_preflight 2>/dev/null; then
   echo "Unsafe transitive package removal accepted" >&2
   exit 1
fi
! grep -q -- 'remove -y' "$RRPK_TEST_LOG"
echo 'PASS: upfront optional removal batch, no extra packages, no repeat prompts'
