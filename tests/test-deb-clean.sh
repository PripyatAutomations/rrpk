#!/usr/bin/env bash
# Run against a checked-out source repo, without modifying it or building.
set -euo pipefail
source_dir=$(realpath "${1:?usage: test-deb-clean.sh SOURCE_CHECKOUT}")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/source/debian/source" "$tmp/source/debian/patches"
cp "$source_dir/debian/control" "$source_dir/debian/clean-generated.sh" "$tmp/source/debian/"
cp "$source_dir/.gitignore" "$tmp/source/"
cd "$tmp/source"
git init -q
mapfile -t packages < <(awk '/^Package:[[:space:]]*/ {print $2}' debian/control)
(("${#packages[@]}")) || { echo "No packages in control" >&2; exit 1; }
for package in "${packages[@]}"; do
    mkdir -p "debian/$package/usr/lib" "debian/$package-dbgsym/usr/lib"
    touch "debian/$package/usr/lib/staged" "debian/$package-dbgsym/usr/lib/staged"
    touch "debian/$package.install" "debian/$package.postinst"
    git check-ignore -q "debian/$package/usr/lib/staged"
    git check-ignore -q "debian/$package-dbgsym/usr/lib/staged"
    if git check-ignore -q "debian/$package.install" || git check-ignore -q "debian/$package.postinst"; then
        echo "Packaging metadata incorrectly ignored for $package" >&2; exit 1
    fi
done
mkdir -p debian/tmp debian/.debhelper debian/local-not-generated
touch debian/files debian/debhelper-build-stamp debian/example.log debian/example.substvars debian/example.postinst.debhelper
touch debian/rules debian/source/format debian/patches/series debian/local-not-generated/keep
touch ../result.deb ../result.changes ../result.buildinfo
# Exercise portable fallback without relying on the runner's debhelper.
mkdir "$tmp/bin"
for cmd in dirname awk rm; do ln -s "$(command -v "$cmd")" "$tmp/bin/$cmd"; done
PATH="$tmp/bin" /bin/sh debian/clean-generated.sh
PATH="$tmp/bin" /bin/sh debian/clean-generated.sh
for package in "${packages[@]}"; do
    [[ ! -e debian/$package && ! -e debian/$package-dbgsym ]]
    [[ -f debian/$package.install && -f debian/$package.postinst ]]
done
for generated in debian/tmp debian/.debhelper debian/files debian/debhelper-build-stamp debian/example.log debian/example.substvars debian/example.postinst.debhelper; do
    [[ ! -e $generated ]]
done
for retained in debian/control debian/rules debian/source/format debian/patches/series debian/local-not-generated/keep ../result.deb ../result.changes ../result.buildinfo; do
    [[ -f $retained ]]
done
echo "PASS: all package staging trees ignored and removed; metadata and outputs preserved ($source_dir)"
