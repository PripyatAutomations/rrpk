#!/usr/bin/env python3
"""Exercise the toolkit CLI dispatch before any package scripts run.

This isolates the real leading-option parser and never builds packages,
touches sources, invokes package managers or triggers CI.
"""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
text = (root / "toolkit").read_text()
start = text.index("if [[ ${0##*/} == reinstall.sh ]]")
end = text.index("# The short command works both", start)
parser = text[start:end]
probe = parser + '\nprintf "ACTION:%s\\n" "$action"\nprintf "ARG:%s\\n" "$@"\n'


def check(args, action, remaining):
    process = subprocess.run(
        ["bash", "-c", 'set -euo pipefail; ' + probe, "toolkit", *args],
        text=True, capture_output=True, check=True,
    )
    expected = [f"ACTION:{action}", *(f"ARG:{x}" for x in remaining)]
    assert process.stdout.splitlines() == expected, (
        args, process.stdout, expected
    )


check(["-c", "v1.2.1-pre", "update"], "update", ["-c", "v1.2.1-pre"])
check(["update", "-c", "v1.2.1-pre"], "update", ["-c", "v1.2.1-pre"])
check(["-c", "v1.2.1-pre"], "build", ["-c", "v1.2.1-pre"])
check(["-c", "v1.2.1-pre", "-j4", "build"], "build",
      ["-c", "v1.2.1-pre", "-j4"])
check(["-j", "8", "-c", "dev", "modules"], "modules",
      ["-j", "8", "-c", "dev"])
check(["--collection=v1.2.1-pre", "update"], "update",
      ["--collection=v1.2.1-pre"])
check(["-l", "4", "-c", "dev", "update"], "update",
      ["-l", "4", "-c", "dev"])
check(["-l", "-c", "dev", "update"], "update", ["-l", "-c", "dev"])
check(["-c", "dev", "collection", "status"], "collection",
      ["-c", "dev", "status"])
check([], "help", [])
print("PASS: leading source selectors preserve the requested toolkit action")
