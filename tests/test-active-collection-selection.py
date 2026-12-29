#!/usr/bin/env python3
"""Source-level regression for shared active source collection semantics."""
from pathlib import Path

root=Path(__file__).resolve().parents[1]
collections=(root/"scripts/collections.sh").read_text()
menu=(root/"packaging/menuconfig.sh").read_text()
config=(root/"packaging/build-config.sh").read_text()
scope=(root/".package-scope.sh").read_text()
assert 'exec bash scripts/collections.sh use "$name"' in collections
assert 'bash scripts/fetch-all.sh --collection "$name" "$@" || exit $?' in collections
assert 'RRPK_CFG_COLLECTION=$name' in collections
assert 'rrpk_config_save || exit $?' in collections
# Menuconfig must only save after a successful source switch.
tail=menu[menu.rfind("# Match 'collection use'"):]
assert tail.index('bash scripts/fetch-all.sh --collection "$RRPK_CFG_COLLECTION"') < tail.index('rrpk_config_save || exit $?')
assert 'RRPK_CFG_COLLECTION=$choice' in menu
assert 'RRPK_CFG_COLLECTION=dev' in config
assert 'RRPK_DEFAULT_COLLECTION=${RRPK_CFG_COLLECTION:-dev}' in scope
# Editing a ref retains the existing form; set NAME alone is selection.
assert '[[ $# == 3 || $# == 4 ]]' in collections
assert 'if [[ $# == 1 ]]; then' in collections
print("PASS: menuconfig, collection use, and collection set NAME share persisted selection")
