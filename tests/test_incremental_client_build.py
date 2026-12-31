#!/usr/bin/env python3
"""Source-only guard for incremental RustyRig client rebuild decisions.

Opt-in: python3 tests/test_incremental_client_build.py
Does not compile, install, or run make.
"""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
rebuild_path = root / "packaging/rebuild-state.sh"
rebuild = rebuild_path.read_text()
# Syntax-only Bash validation: no make invocation or package operations.
subprocess.run(["bash", "-n", str(rebuild_path)], check=True)
assert "rrpk_rebuild_client_depfiles_ready()" in rebuild
assert "[[ $module == rustyrig-client ]]" in rebuild
assert '[[ -s ${object%.o}.d ]]' in rebuild
assert "header changed without complete compiler dependency files" in rebuild
assert "reason='build recipe changed'" in rebuild
assert "git -C \"src/$module\" diff --name-only -z" in rebuild
assert 'touch -c -- "src/$module/$changed_path"' in rebuild
assert 'make -C "src/$module" distclean' in rebuild

print("incremental client rebuild source contract: PASS")
