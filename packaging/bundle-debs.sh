#!/usr/bin/env bash
# Archive only the last fully verified current build; never collect stray .debs.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
. .last-good.sh
name=${1:-}
[[ $# == 1 && $name =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || { echo "Usage: toolkit.sh bundle NAME" >&2; exit 2; }
rrpk_last_good_read_manifest "$PWD/deb" "$PWD/deb/.rrpk-good.sha256" || {
    echo "No verified complete build in deb/" >&2; exit 1;
}
arch=$(dpkg --print-architecture)
codename=$(sed -n 's/^VERSION_CODENAME=//p' /etc/os-release | tr -d '"')
codename=${codename:-unknown}
[[ $codename =~ ^[A-Za-z0-9._-]+$ && $arch =~ ^[a-z0-9-]+$ ]] || exit 1
stem="rustyrig-$name-$codename-$arch"
mkdir -p dist
[[ ! -e dist/$stem.tar.gz && ! -e dist/$stem.tar.gz.sha256 ]] || { echo "Bundle already exists: $stem" >&2; exit 1; }
stage=$(mktemp -d)
out=$(mktemp dist/.bundle.XXXXXXXX)
trap 'rm -rf -- "$stage"; rm -f -- "$out"' EXIT
mkdir "$stage/$stem"
for f in "${RRPK_GOOD_FILES[@]}"; do
    pkg_arch=$(dpkg-deb -f "deb/$f" Architecture)
    [[ $pkg_arch == all || $pkg_arch == "$arch" ]] || { echo "Wrong architecture: $f" >&2; exit 1; }
    cp -- "deb/$f" "$stage/$stem/$f"
done
cp -- deb/.rrpk-good.sha256 "$stage/$stem/SHA256SUMS"
(cd "$stage/$stem" && sha256sum -c SHA256SUMS)
if [[ -f deb/.rrpk-sources.refs ]]; then
    cp -- deb/.rrpk-sources.refs "$stage/$stem/SOURCE-REFS"
fi
cat > "$stage/$stem/INSTALL.txt" <<EOF
RustyRig Debian package bundle: $name
Built for Debian-family $codename / $arch. Not a universal Linux binary.
Review your distribution and architecture before installing.

  sha256sum -c SHA256SUMS
  sudo apt update
  sudo apt install ./*.deb

The last command installs the entire assortment, including both client
and server, development SDKs and any included optional packages. For
a smaller installation choose only the packages you need; APT resolves
dependencies from the configured distribution repositories and the
local packages supplied on the command line. Do not mix package sets
from different collections. Do not run the server until configured.
EOF
tar -czf "$out" -C "$stage" "$stem"
mv -- "$out" "dist/$stem.tar.gz"
(cd dist && sha256sum "$stem.tar.gz" > "$stem.tar.gz.sha256")
printf 'Bundle: dist/%s.tar.gz\n' "$stem"
