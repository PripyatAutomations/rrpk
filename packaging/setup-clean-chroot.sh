#!/usr/bin/env bash
# Create/update a pristine Debian sid pbuilder base. Nothing installed in the host root filesystem.
set -euo pipefail
cd "$(dirname "$0")/.."
base="${RRPK_PBUILDER_BASE:-$PWD/.pbuilder/sid-base.tgz}"
mirror="${RRPK_DEBIAN_MIRROR:-https://deb.debian.org/debian}"
mkdir -p "$(dirname "$base")"
command -v pbuilder >/dev/null || { echo "Install pbuilder and debootstrap first" >&2; exit 1; }
if (( EUID == 0 )); then root=(); else root=(sudo); fi
if [[ -f $base ]]; then
  "${root[@]}" pbuilder --update --basetgz "$base" --override-config --distribution sid --mirror "$mirror"
else
  "${root[@]}" pbuilder --create --basetgz "$base" --distribution sid --mirror "$mirror" --components main --debootstrapopts --variant=buildd
fi
echo "Ready: $base"
