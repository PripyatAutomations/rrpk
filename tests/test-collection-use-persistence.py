#!/usr/bin/env python3
"""Regression: collection use persists only after a successful source switch.

Run without touching a real rrpk config or making network/build requests.
"""
from pathlib import Path
import os
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = (root / "scripts/collections.sh").read_text()
start = source.index("    use)\n")
end = source.index("    save)\n", start)
use_case = source[start:end]
shell = """
set -euo pipefail
name=v1.2.1-pre
set -- "$name"
rrpk_collection_name_ok() { [[ "$1" == v1.2.1-pre ]]; }
usage() { :; }
rrpk_config_load() {
    RRPK_CFG_COLLECTION=dev
    RRPK_CFG_JOBS=8
}
rrpk_config_save() {
    printf '%s %s\\n' "$RRPK_CFG_COLLECTION" "$RRPK_CFG_JOBS" > saved-selection
}
case use in
""" + use_case + """
esac
"""
with tempfile.TemporaryDirectory() as folder:
    wd = Path(folder)
    (wd / "scripts").mkdir()
    fetch = wd / "scripts/fetch-all.sh"
    fetch.write_text("#!/bin/bash\nprintf '%s\\n' \"$*\" > attempted-fetch\nexit \"${FETCH_RESULT:-0}\"\n")
    # Bash explicitly invoked by the source case; executable bit not needed.
    success = subprocess.run(["bash", "-c", shell], cwd=wd,
                             text=True, capture_output=True, check=True)
    assert (wd / "saved-selection").read_text() == "v1.2.1-pre 8\n"
    assert (wd / "attempted-fetch").read_text() == "--collection v1.2.1-pre\n"
    assert "Active build collection saved" in success.stdout

    (wd / "saved-selection").unlink()
    failure = subprocess.run(["bash", "-c", shell], cwd=wd,
                             env={**os.environ, "FETCH_RESULT": "17"},
                             text=True, capture_output=True)
    assert failure.returncode == 17
    assert not (wd / "saved-selection").exists(), "failed fetch must not change saved config"
print("PASS: collection use selects persistent build collection after successful fetch")
