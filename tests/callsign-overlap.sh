#!/usr/bin/env bash
set -euo pipefail
command -v dpkg-deb >/dev/null || exit 0
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/packaging"
cp "$(dirname "$0")/../packaging/repair-callsign-overlap.sh" "$work/packaging/repair-callsign-overlap.sh"
mkdir -p "$work/deb"
arch=$(dpkg --print-architecture)
for name in rustyrig-common rustyrig-server; do
    packagearch=all
    [[ $name != rustyrig-server ]] || packagearch=$arch
    root="$work/$name"
    mkdir -p "$root/DEBIAN" "$root/etc/rustyrig"
    cat > "$root/DEBIAN/control" <<EOF
Package: $name
Version: 1.0.6+r99
Architecture: $packagearch
Maintainer: Package Test <test@example.invalid>
Description: Test package with foreign conffile
EOF
    printf 'test=1\n' > "$root/etc/rustyrig/callsign-lookup.cfg"
    printf '/etc/rustyrig/callsign-lookup.cfg\n' > "$root/DEBIAN/conffiles"
    printf 'dummyhash  etc/rustyrig/callsign-lookup.cfg\n' > "$root/DEBIAN/md5sums"
    dpkg-deb --build --root-owner-group "$root" \
        "$work/deb/${name}_1.0.6+r99_${packagearch}.deb" >/dev/null
done
bash -n "$work/packaging/repair-callsign-overlap.sh"
(cd "$work" && bash packaging/repair-callsign-overlap.sh 1.0.6+r99 --prepare-only)
echo 'PASS: repaired local package archives with no root or package installation'
