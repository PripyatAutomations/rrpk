#!/usr/bin/env python3
"""List published daily tags carrying a verified Debian package bundle.

No release is considered successful merely because its Git tag exists.
The publishing CI job adds the bundle, checksum, and SOURCE-REFS only after
the package build and regression gate pass.
"""
import json
import re
import sys

try:
    releases = json.load(sys.stdin)
    if not isinstance(releases, list):
        raise ValueError("expected a list of GitHub releases")
    for release in releases:
        if not isinstance(release, dict) or release.get("draft"):
            continue
        tag = release.get("tag_name", "")
        if not isinstance(tag, str) or not re.fullmatch(r"\d{8}\.\d{2}-daily", tag):
            continue
        assets = {
            a["name"] for a in release.get("assets", [])
            if isinstance(a, dict) and isinstance(a.get("name"), str)
            and a.get("size", 0) > 0 and a.get("state", "uploaded") == "uploaded"
        }
        prefix = f"rustyrig-{tag}-"
        bundles = [
            name for name in assets
            if name.startswith(prefix) and name.endswith(".tar.gz")
        ]
        if "SOURCE-REFS" in assets and any(
            bundle + ".sha256" in assets for bundle in bundles
        ):
            print(tag)
except (ValueError, TypeError, KeyError, json.JSONDecodeError) as exc:
    print(f"Invalid GitHub release metadata: {exc}", file=sys.stderr)
    sys.exit(2)
