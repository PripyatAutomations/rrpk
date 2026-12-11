#!/usr/bin/env python3
"""Audit tracked native includes across independent source repositories."""
import pathlib
import re
import subprocess
import sys

root = pathlib.Path(__file__).resolve().parent.parent
pattern = re.compile(r'^\s*#\s*include\s*"([^"]+)"', re.M)
suffixes = {".c", ".h", ".cc", ".cpp", ".hpp", ".inc"}
errors = 0
checked = 0
modules = sys.argv[1:] or ["librustyaxe", "librrprotocol", "callsign-lookup",
    "librustyrig", "rustyrig-client", "rustyrig-rrserver",
    "rustyrig-rrbridge", "rustyrig-modems", "rustyrig-modems-gpl3"]
for name in modules:
    repo = root / "src" / name
    if not (repo / ".git").exists():
        print(f"SKIP {name}: checkout missing")
        continue
    paths = subprocess.check_output(["git", "-C", str(repo), "ls-files", "-z"]).decode().split("\0")
    tracked = set(paths)
    for path in paths:
        source = repo / path
        if source.suffix not in suffixes or not source.is_file():
            continue
        checked += 1
        data = source.read_text(errors="replace")
        for match in pattern.finditer(data):
            header = match.group(1)
            if not header.startswith("../"):
                continue
            target = (source.parent / header).resolve()
            try:
                relative = target.relative_to(repo.resolve()).as_posix()
            except ValueError:
                relative = None
            if relative is None or relative not in tracked:
                line = data.count("\n", 0, match.start()) + 1
                print(f"{name}/{path}:{line}: unresolved relative include {header}")
                errors += 1
print(f"Header audit: {checked} tracked native files; {errors} unresolved relative includes")
sys.exit(bool(errors))
