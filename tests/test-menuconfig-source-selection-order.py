#!/usr/bin/env python3
"""Menuconfig must not change source checkouts before user selection."""
from pathlib import Path

root=Path(__file__).resolve().parents[1]
menu=(root/"packaging/menuconfig.sh").read_text()
start=menu.index("rrpk_config_load")
choice=menu.index("menu_collections || exit $?")
save=menu.index("rrpk_config_save || exit $?")
prior=menu[start:choice]
assert "rrpk_update_toolkit || exit $?" in prior, "Update only rrpk master before opening UI"
assert "scripts/update-all.sh" not in prior, "No source update before choice"
assert "packaging/menuconfig-setup.sh --before" not in prior
assert "scripts/fetch-all.sh" not in prior
assert ". scripts/rrpk-self-update.sh" in prior
after=menu[choice:save]
assert 'bash scripts/fetch-all.sh --collection "$RRPK_CFG_COLLECTION"' in after
assert after.index('bash scripts/fetch-all.sh --collection "$RRPK_CFG_COLLECTION"') < save-choice
assert "rrpk_config_save" not in prior, "Do not change saved source preference before choice"
print("PASS: menuconfig updates rrpk only, opens selection, then fetches chosen sources")
