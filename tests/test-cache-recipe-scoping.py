#!/usr/bin/env python3
"""Regression guard for per-module Debian recipe keys. Does not compile or install."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
cache = (root / "packaging/build-cache.sh").read_text()
driver = (root / "packaging/build-debs.sh").read_text()

# A GTK-only option must not enter shared-library package fingerprints.
assert 'recipe=rrpk-deb-incremental-v2' in cache
assert 'if [[ $module == rustyrig-client ]]; then' in cache
assert 'client-opt-notify=%s' in cache
assert 'declare -f rrpk_compile_module' not in cache
assert 'RRPK_CACHE_DEPENDENCIES_MIGRATABLE' in cache
assert 'module_cached_safe[$dep]' in driver
assert 'module_cached_safe[$x]=1' in driver

# Runtime check in isolated Git fixtures; no make, dpkg or installation.
with tempfile.TemporaryDirectory() as directory:
    for name in ("librustyaxe", "rustyrig-client"):
        source = Path(directory, "src", name)
        source.mkdir(parents=True)
        subprocess.run(["git", "init", "-q", str(source)], check=True)
        (source / "source.c").write_text("int sample;\n")
        subprocess.run(["git", "-C", str(source), "add", "source.c"], check=True)
        subprocess.run(["git", "-C", str(source), "-c", "user.name=Test",
                        "-c", "user.email=test@example.invalid", "commit", "-qm", "init"],
                       check=True)
    script = f'''
set -euo pipefail
cd "{directory}"
. "{root}/packaging/build-cache.sh"
rrpk_dependency_key=''
WITH_SSTV=no
RRPK_CFG_OPT_NOTIFY=0
sdk_before=$(rrpk_build_inputs librustyaxe '')
client_before=$(rrpk_build_inputs rustyrig-client '')
RRPK_CFG_OPT_NOTIFY=1
sdk_after=$(rrpk_build_inputs librustyaxe '')
client_after=$(rrpk_build_inputs rustyrig-client '')
[[ $sdk_before == "$sdk_after" ]]
[[ $client_before != "$client_after" ]]
'''
    subprocess.run(["bash", "-c", script], check=True)
print("PASS: GTK-only configuration does not invalidate librustyaxe")
