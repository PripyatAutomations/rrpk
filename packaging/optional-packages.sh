#!/usr/bin/env bash
# Explicit, Debian-only optional Recommends/Suggests selections.
# Nothing is installed by menuconfig. Unselected options are never removed.
set -euo pipefail
cd "$(dirname -- "${BASH_SOURCE[0]}")/.."
. packaging/build-config.sh
. packaging/manager.sh
rrpk_config_load
[[ $(rrpk_package_family) == deb ]] || {
    echo 'Optional package selection supports Debian/Devuan APT only.' >&2
    exit 2
}
mode=${1:---list-missing}
case "$mode" in --list|--list-missing|--install) ;; *)
    echo 'Usage: packaging/optional-packages.sh [--list|--list-missing|--install]' >&2
    exit 2 ;;
esac
names=() kinds=()
add() {
    local kind=$1 package=$2 existing
    for existing in "${names[@]}"; do
        [[ $existing != "$package" ]] || return 0
    done
    names+=("$package")
    kinds+=("$kind")
}
# Build-time SDK for the GTK notification feature. build-debs.sh forwards
# this same selection as USE_LIBNOTIFY=true into Debian's inner make.
if ((RRPK_CFG_CLIENT && RRPK_CFG_CLIENT_GTK && RRPK_CFG_OPT_NOTIFY)); then
    add 'Build extra' libnotify-dev
fi
((RRPK_CFG_OPT_HAMRADIO_FILES)) && add Recommend hamradio-files
if ((RRPK_CFG_SERVER && RRPK_CFG_SERVER_HAMLIB && RRPK_CFG_OPT_HAMLIB_TOOLS)); then
    add Suggest libhamlib-utils
fi
if ((RRPK_CFG_SERVER && RRPK_CFG_SERVER_GPSD && RRPK_CFG_OPT_GPSD_TOOLS)); then
    add Suggest gpsd-tools
fi
if ((RRPK_CFG_OPT_RTLSDR_TOOLS &&
      ((RRPK_CFG_SERVER && RRPK_CFG_SERVER_RTLSDR) ||
       (RRPK_CFG_CLIENT && RRPK_CFG_CLIENT_RTLSDR)))); then
    add Suggest rtl-sdr
fi
if ((RRPK_CFG_OPT_ALSA_TOOLS && (RRPK_CFG_ALSA || RRPK_CFG_CLIENT))); then
    add Recommend alsa-utils
fi
if ((RRPK_CFG_OPT_DEBUG_TOOLS)); then
    add Suggest gdb
    add Suggest strace
fi
if ((${#names[@]})); then
    command -v apt-cache >/dev/null || {
        echo 'APT metadata is unavailable (apt-cache not found).' >&2; exit 2;
    }
fi
missing=()
for i in "${!names[@]}"; do
    package=${names[i]}
    # Already-installed options remain valid even when a repository was
    # disabled or APT has no current candidate for that architecture.
    installed=$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || :)
    if [[ $installed != installed ]]; then
        candidate=$(apt-cache policy "$package" | sed -n 's/^[[:space:]]*Candidate: //p' | head -n1)
        if [[ -z $candidate || $candidate == '(none)' ]]; then
            echo "Selected optional package unavailable from APT: $package" >&2
            exit 2
        fi
        missing+=("$package")
    fi
    if [[ $mode == --list ]]; then
        printf '%-12s %s\n' "${kinds[i]}" "$package"
    fi
done
if [[ $mode == --list ]]; then exit 0; fi
if [[ $mode == --list-missing ]]; then
    (("${#missing[@]}")) && printf '%s\n' "${missing[@]}"
    exit 0
fi
((${#missing[@]})) || {
    echo 'All selected optional packages are already installed.'
    exit 0
}
echo 'Selected OPTIONAL packages (not required Build-Depends):'
printf '  %s\n' "${missing[@]}"
echo 'APT transaction preview (no packages may be removed):'
apt-get --assume-no --no-remove --no-install-recommends --simulate install -- "${missing[@]}" || {
    echo 'APT could not produce a safe optional-package transaction.' >&2
    exit 2
}
if ! (: </dev/tty >/dev/tty) 2>/dev/null; then
    echo 'Optional packages require interactive approval; use --list-missing to preview.' >&2
    exit 2
fi
printf 'Install these optional packages? [Y/n] ' >/dev/tty
read -r approval </dev/tty || exit 2
case "${approval,,}" in
    ""|y|yes) ;;
    *) echo 'Optional packages skipped; existing packages unchanged.'; exit 0 ;;
esac
# No --autoremove, no implicit recommends, refuse removals.
if ((EUID == 0)); then
    apt-get install --no-remove --no-install-recommends -- "${missing[@]}"
elif command -v sudo >/dev/null; then
    sudo apt-get install --no-remove --no-install-recommends -- "${missing[@]}"
else
    echo 'Install these selected optional packages as root, then retry.' >&2
    exit 2
fi
