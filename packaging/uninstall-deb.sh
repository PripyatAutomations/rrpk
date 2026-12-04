#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
. .package-scope.sh
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

# Remove only selected application packages. Deliberately retain shared
# development libraries, fwdsp and bridge: other Pripyat software may use
# them, and removing them can cause APT to remove the opposite side.
packages=()
if [[ "$RRPK_SCOPE" != client ]]; then
    packages+=(rustyrig-server-hamlib rustyrig-server-gpsd rustyrig-server)
fi
if [[ "$RRPK_SCOPE" != server ]]; then
    packages+=(rustyrig-client-gtk rustyrig-client gmatrix)
fi
installed=()
for package in "${packages[@]}"; do
    status=$(dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)
    if [[ "$status" == "install ok installed" ||
          "$status" == "install ok unpacked" ||
          "$status" == "install ok half-configured" ]]; then
        installed+=("$package")
    fi
done
if (("${#installed[@]}" == 0)); then
    echo "No selected $RRPK_SCOPE application packages installed."
    exit 0
fi
printf 'Removing selected %s packages:\n' "$RRPK_SCOPE"
printf '  %s\n' "${installed[@]}"
sudo apt-get remove -- "${installed[@]}"
