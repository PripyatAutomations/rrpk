#!/bin/bash
# Explicit opt-in rollback to the one validated last-good build.
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .last-good.sh

if (($#)); then
    echo "Usage: ./restore-last-good.sh (no arguments)" >&2
    exit 2
fi
if ! rrpk_last_good_read_manifest "$PWD/last-good" "$PWD/last-good/SHA256SUMS"; then
    echo "No complete, verified last-good/ snapshot available." >&2
    exit 1
fi
packages=()
for file in "${RRPK_GOOD_FILES[@]}"; do
    # Do not install optional backends or packages that were not previously
    # installed. Downgrade only the packages currently on the machine.
    package=$(dpkg-deb -f "last-good/$file" Package)
    arch=$(dpkg-deb -f "last-good/$file" Architecture)
    query=$package
    [[ $arch == all ]] || query="$package:$arch"
    if [[ $(dpkg-query -W -f='${Status}' "$query" 2>/dev/null || :) != 'install ok installed' ]]; then
        echo "Skipping $package ($arch), not currently installed."
        continue
    fi
    packages+=("./last-good/$file")
done
(("${#packages[@]}")) || { echo "No installed packages match last-good/." >&2; exit 1; }

rrpk_root() {
    if ((EUID==0)); then "$@"; else sudo -- "$@"; fi
}
echo "Rollback candidate packages:"
printf '  %s\n' "${packages[@]}"
# Force simulation first and refuse all proposed removals. Downgrades are
# explicitly requested here; ordinary build/reinstall never downgrades.
plan=$(LC_ALL=C rrpk_root apt-get --simulate --assume-no --no-remove \
    --no-install-recommends --allow-downgrades install -- "${packages[@]}") || {
    echo "APT cannot safely restore this snapshot." >&2
    exit 1
}
if grep -Eq '^(Remv |Purg )' <<< "$plan"; then
    echo "Refusing restore: APT proposed removals." >&2
    exit 1
fi
echo "$plan"
echo
read -r -p "Restore the packages above? [y/N] " answer
[[ $answer == [yY] || $answer == [yY][eE][sS] ]] || exit 0
rrpk_root apt-get install -y --no-remove --allow-downgrades \
    --no-install-recommends -- "${packages[@]}"
echo "Restored installed packages from last-good/. Snapshot retained."
