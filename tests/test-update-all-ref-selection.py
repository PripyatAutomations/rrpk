#!/usr/bin/env python3
"""Ensure one source selection path and no accidental main checkout on update."""
from pathlib import Path

root=Path(__file__).resolve().parents[1]
update=(root/"scripts/update-all.sh").read_text()
fetch=(root/"scripts/fetch-all.sh").read_text()
menu=(root/"packaging/menuconfig.sh").read_text()
self_update=(root/"scripts/rrpk-self-update.sh").read_text()
scope=(root/".package-scope.sh").read_text()
resolver=(root/"scripts/source-refs.sh").read_text()
build=(root/"packaging/build-debs.sh").read_text()

assert 'rrpk_scope_parse "$@"' in update
assert 'rrpk_update_toolkit || exit $?' in update
assert 'rrpk_select_refs' in update
assert 'rrpk_select_refs' in fetch
assert 'rrpk_select_refs' in resolver
assert 'git -C "$dir" merge' not in update, "Legacy direct source updater resurrected"
assert "git clone" not in update, "Cloning belongs in source ref resolver"
assert "git pull" not in update, "Toolkit-only updates belong in shared helper"
assert 'git -C "$root" pull --ff-only' in self_update
assert 'rrpk_update_requires_restart' in self_update
assert "return 75" in self_update
assert 'rrpk_update_toolkit || exit $?' in menu
assert 'scripts/update-all.sh --collection' not in menu
assert 'rrpk_config_load' in scope
assert 'RRPK_DEFAULT_COLLECTION=${RRPK_CFG_COLLECTION:-dev}' in scope
assert './scripts/update-all.sh "$@"' in build
print("PASS: source updater uses one collection-aware resolver and shared toolkit pull")
