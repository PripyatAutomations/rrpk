#!/usr/bin/env bash
# Optional dependencies for headless RustyRig integration tests.
# Normal builds and package installation do not need an X server.
set -euo pipefail

if (( EUID != 0 )); then
    echo "Run as root: sudo ./install-deb-test-deps.sh" >&2
    exit 1
fi

apt-get install -- xvfb xauth

for package in xvfb xauth; do
    status=$(dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)
    if [[ "$status" != "install ok installed" ]]; then
        echo "Test dependency not fully installed: $package" >&2
        exit 1
    fi
done

echo "Headless GTK test dependencies are ready."
