#!/usr/bin/env bash
# Verify debug symbols remain an explicit, saved Debian packaging choice.
set -euo pipefail
cd "$(dirname "$0")/.."

for script in packaging/build-config.sh packaging/menuconfig.sh \
    packaging/build-debs.sh packaging/install-deb.sh; do
    bash -n "$script"
done

# Loading an older configuration must leave the new option disabled.
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
printf 'RRPK_CFG_SERVER=1\nRRPK_CFG_CLIENT=1\n' > "$tmp"
RRPK_CONFIG_FILE="$tmp" bash -c '
    set -e
    . packaging/build-config.sh
    rrpk_config_load
    [[ $RRPK_CFG_DEBUG_SYMBOLS == 0 ]]
    RRPK_CFG_DEBUG_SYMBOLS=1
    rrpk_config_save
    rrpk_config_load
    [[ $RRPK_CFG_DEBUG_SYMBOLS == 1 ]]
    grep -Fxq RRPK_CFG_DEBUG_SYMBOLS=1 "$RRPK_CONFIG_FILE"
'
python3 - <<'PY'
from pathlib import Path
conf = Path('packaging/build-config.sh').read_text()
menu = Path('packaging/menuconfig.sh').read_text()
build = Path('packaging/build-debs.sh').read_text()
install = Path('packaging/install-deb.sh').read_text()
assert 'RRPK_CFG_DEBUG_SYMBOLS=0' in conf
assert 'DEBUG_SYMBOLS "Build and install -dbgsym packages' in menu
assert 'if ((RRPK_CFG_DEBUG_SYMBOLS)); then' in build
assert 'noautodbgsym' in build
assert 'if [[ $package_name == *-dbgsym ]] && ((!RRPK_CFG_DEBUG_SYMBOLS)); then' in build
assert '((RRPK_CFG_DEBUG_SYMBOLS))' in install
print('PASS: saved menu choice controls debug symbols, default OFF')
PY
