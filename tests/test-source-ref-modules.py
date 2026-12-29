#!/usr/bin/env python3
"""Guard source-ref module boundaries and backwards-compatible entry point."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
scripts=root/"scripts"
entry=(scripts/"source-refs.sh").read_text()
files=["source-collection-defs.sh","source-git-safety.sh","source-sync.sh"]
for name in files:
    assert f'/scripts/{name}"' in entry, f"missing loader: {name}"
parts={name:(scripts/name).read_text() for name in files}
all_text="\n".join(parts.values())
functions=[
    "rrpk_ref_error", "rrpk_collection_name_ok","rrpk_module_ok",
    "rrpk_ref_ok","rrpk_collection_file","rrpk_collection_load",
    "rrpk_clone_source","rrpk_debian_excludes","rrpk_source_preflight",
    "rrpk_default_branch","rrpk_remote_branch_exists","rrpk_track_branch",
    "rrpk_select_refs"
]
for func in functions:
    assert all_text.count(func+"()") == 1, f"missing or duplicate {func}"
assert "rrpk_collection_file()" in parts["source-collection-defs.sh"]
assert "rrpk_source_preflight()" in parts["source-git-safety.sh"]
assert "rrpk_select_refs()" in parts["source-sync.sh"]
sync=parts["source-sync.sh"]
assert sync.index("rrpk_source_preflight") < sync.index('git -C "$dir" switch')
assert sync.index("source selection changed") < sync.index('git -C "$dir" switch')
assert "git -C \"$dir\" merge --no-overwrite-ignore --ff-only" in sync
assert "git -C \"$dir\" submodule update --init --recursive" in sync
test=(root/"tests/test-source-refs.sh").read_text()
for name in files:
    assert '"$root/scripts/'+name+'"' in test
print("PASS: ref modules, preflight and build-state ordering preserved")
