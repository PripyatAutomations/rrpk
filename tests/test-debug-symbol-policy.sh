#!/usr/bin/env bash
# Verify debug symbols remain an explicit, saved Debian packaging choice.
set -euo pipefail
cd "$(dirname "$0")/.."

for script in packaging/build-config.sh packaging/menuconfig.sh \
    packaging/build-debs.sh packaging/install-deb.sh \
    packaging/optional-removals.sh; do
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
# The exact Louis upgrade case: old +r1 debug symbols must be removable
# when replacing the matching binary with +r2 and dbgsym disabled.
(
    . packaging/optional-removals.sh
    RRPK_CFG_DEBUG_SYMBOLS=0
    RRPK_INSTALL_BASE_PACKAGES=(
        librustyaxe1 librustyaxe-alsa librustyaxe-http-curl
        librustyaxe-pulseaudio librustyirc1 librustyscript1
        librustyui1 librustyui-curses1 librustyui-gtk1
    )
    simulation=$(cat <<'APT'
Remv librustyaxe-alsa-dbgsym [1.2.0-1+r1]
Remv librustyaxe-http-curl-dbgsym [1.2.0-1+r1]
Remv librustyaxe-pulseaudio-dbgsym [1.2.0-1+r1]
Remv librustyaxe1-dbgsym [1.2.0-1+r1]
Remv librustyirc1-dbgsym [1.2.0-1+r1]
Remv librustyscript1-dbgsym [1.2.0-1+r1]
Remv librustyui-curses1-dbgsym [1.2.0-1+r1]
Remv librustyui-gtk1-dbgsym [1.2.0-1+r1]
Remv librustyui1-dbgsym [1.2.0-1+r1]
APT
)
    removals=()
    rrpk_optional_removal_plan librustyaxe "$simulation" removals
    [[ ${#removals[@]} == 9 ]]
    rrpk_dbgsym_only_plan "$simulation" removals
    [[ ${#removals[@]} == 9 ]]
    # No user approval, no transaction. The explicit override only approves
    # the already validated names and is never a bypass for the whitelist.
    RRPK_CONFIRM_OPTIONAL_REMOVALS=1 rrpk_optional_removal_confirm librustyaxe "${removals[@]}"
    if rrpk_optional_removal_plan librustyaxe "${simulation}
Remv rustyrig-server [1.2.0-1+r1]" removals 2>/dev/null; then
        echo "FAIL: removed a protected application" >&2; exit 1
    fi
    if rrpk_dbgsym_only_plan "${simulation}
Remv unrelated-dbgsym [1.0]" removals 2>/dev/null; then
        echo "FAIL: permitted unrelated debug-symbol package" >&2; exit 1
    fi
    RRPK_CFG_DEBUG_SYMBOLS=1
    if rrpk_dbgsym_only_plan "$simulation" removals 2>/dev/null; then
        echo "FAIL: removed debug-symbol packages when debug symbols enabled" >&2
        exit 1
    fi
)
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
