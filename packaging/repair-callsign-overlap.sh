#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Recover only the known r31 callsign conffile ownership collision.
# Repack copies of the two faulty local .debs; never modify source packages,
# installed configuration, or the original artifacts.
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-1.0.6+r31}"
if [[ ! $version =~ ^[0-9][a-zA-Z0-9.+:~_-]*$ ]]; then
    echo "Invalid package version" >&2
    exit 2
fi
arch=$(dpkg --print-architecture)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
repaired=()
for name in rustyrig-common rustyrig-server; do
    pkgarch=all
    [[ $name != rustyrig-server ]] || pkgarch=$arch
    src="deb/${name}_${version}_${pkgarch}.deb"
    if [[ ! -r $src ]] ||
       [[ $(dpkg-deb -f "$src" Package 2>/dev/null) != "$name" ]] ||
       [[ $(dpkg-deb -f "$src" Version 2>/dev/null) != "$version" ]] ||
       [[ $(dpkg-deb -f "$src" Architecture 2>/dev/null) != "$pkgarch" ]]; then
        echo "Missing or mismatched package: $src" >&2
        exit 1
    fi
    dir="$work/$name"
    mkdir -p "$dir"
    dpkg-deb --raw-extract "$src" "$dir"
    target="$dir/etc/rustyrig/callsign-lookup.cfg"
    if [[ ! -f $target ]]; then
        echo "$src does not contain the known conflicting config file; refusing to rewrite an unrelated package." >&2
        exit 1
    fi
    rm -f -- "$target"
    if [[ -f $dir/DEBIAN/conffiles ]]; then
        sed -i '\|^/etc/rustyrig/callsign-lookup.cfg$|d' "$dir/DEBIAN/conffiles"
    fi
    if [[ -f $dir/DEBIAN/md5sums ]]; then
        sed -i '\|[[:space:]]etc/rustyrig/callsign-lookup.cfg$|d' "$dir/DEBIAN/md5sums"
    fi
    out="$work/${name}_${version}_${pkgarch}.deb"
    dpkg-deb --build --root-owner-group "$dir" "$out" >/dev/null
    repaired+=("$out")
done
# CI and operator validation: verify the repacked archives without invoking
# APT or modifying the installed dpkg database.
if [[ ${2:-} == --prepare-only ]]; then
    for package in "${repaired[@]}"; do
        if dpkg-deb --contents "$package" | grep -Fq '/etc/rustyrig/callsign-lookup.cfg'; then
            echo "Conflicting config still present in $package" >&2
            exit 1
        fi
    done
    echo "PASS: repacked packages do not claim callsign-lookup.cfg"
    exit 0
fi
chmod 0755 "$work"
chmod 0644 "${repaired[@]}"
if (( EUID == 0 )); then
    root=()
else
    root=(sudo --)
fi
# APT must not remove any packages in either the simulation or installation.
plan=$(LC_ALL=C "${root[@]}" apt-get --simulate --no-remove --no-install-recommends install -- "${repaired[@]}")
if grep -Eq '^(Remv |Purg )' <<< "$plan"; then
    echo "APT proposed removing packages; refusing repair." >&2
    exit 1
fi
printf '%s\n' 'Installing corrected temporary r31 packages (original .debs unchanged).'
"${root[@]}" apt-get install -y --no-remove --no-install-recommends -- "${repaired[@]}"
"${root[@]}" dpkg --configure -a
"${root[@]}" dpkg --audit
printf '%s\n' 'Recovery completed. Rebuild RustyRig from corrected main to replace the temporary r31 packages.'
