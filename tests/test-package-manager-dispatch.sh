#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Pure dispatcher tests; never invoke a package-manager operation.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
. "$root/packaging/manager.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
check() {
   local expected=$1 id=$2 like=$3
   printf 'ID=%s\nID_LIKE="%s"\n' "$id" "$like" > "$tmp/os-release"
   [[ $(RRPK_OS_RELEASE="$tmp/os-release" RRPK_PACKAGE_FAMILY='' rrpk_package_family) == "$expected" ]]
}
check deb debian ''
check deb devuan debian
check deb ubuntu debian
check arch arch ''
check arch manjaro arch
check rpm fedora ''
check rpm rocky 'rhel fedora'
printf 'ID=unknown\n' > "$tmp/os-release"
if RRPK_OS_RELEASE="$tmp/os-release" RRPK_PACKAGE_FAMILY='' rrpk_package_family > /dev/null 2>&1; then
   echo "FAIL: unknown distro was silently treated as Debian" >&2; exit 1
fi
[[ $(RRPK_PACKAGE_FAMILY=arch rrpk_package_family) == arch ]]
if RRPK_PACKAGE_FAMILY=bogus rrpk_package_family >/dev/null 2>&1; then
   echo "FAIL: unsupported package family accepted" >&2; exit 1
fi
# Dependencies are installed through toolkit; wrapper is private.
test ! -e "$root/install-deps.sh"
test -f "$root/scripts/install-deps.sh"
bash -n "$root/scripts/install-deps.sh"
grep -Fq 'exec bash "$root/scripts/install-deps.sh"' "$root/toolkit"
grep -Fq "rrpk_sudo_consent 'installing build dependencies'" "$root/toolkit"
test -f "$root/packaging/install-deps-deb.sh"
test -f "$root/uninstall.sh"
bash -n "$root/uninstall.sh"
test -f "$root/packaging/uninstall-deb.sh"
for script in "$root"/packaging/*.sh; do
   bash -n "$script"
done
# Reinstall is a toolkit subcommand, not a separate public wrapper.
test -f "$root/packaging/reinstall-deb.sh"
grep -Fq 'rrpk_package_dispatch reinstall' "$root/toolkit"
grep -Fq "rrpk_sudo_consent 'rebuilding and reinstalling RustyRig'" "$root/toolkit"
grep -Fq 'rrpk_package_dispatch purge "${uninstall_args[@]}"' "$root/toolkit"
grep -Fq 'rrpk_package_dispatch uninstall "${uninstall_args[@]}"' "$root/toolkit"
grep -Fq 'uninstall_purge=0' "$root/toolkit"
# Win64 targets must be explicit, and Linux must never use the native
# Windows build script through an ELF/mislabeled-EXE shortcut.
for cmd in win64-deps win64-build win64-installer; do
   grep -Fq "   $cmd)" "$root/toolkit"
done
for script in "$root/packaging/windows/install-cross-deps.sh" \
              "$root/packaging/windows/installer.sh" \
              "$root/packaging/build-win64-cross.sh"; do
   test -f "$script"
   bash -n "$script"
done
grep -Fq 'MSYSTEM:-} == UCRT64' "$root/packaging/build-win64-cross.sh"
grep -Fq 'rrclient/win32/rrclient.nsi' "$root/packaging/windows/installer.sh"
grep -Fq 'rrclient-gtk.dll' "$root/packaging/windows/installer.sh"
grep -Fq 'msys-2.0.dll' "$root/packaging/windows/installer.sh"
grep -Fq 'exec env RRPK_PURGE=1 bash "$root/packaging/uninstall-deb.sh"' "$root/packaging/manager.sh"
grep -Fq 'apt-get "$operation" -- "${installed[@]}"' "$root/packaging/uninstall-deb.sh"
grep -Fq 'config-files) [[ $purging == 1 ]] && installed+=("$package")' "$root/packaging/uninstall-deb.sh"
grep -Fq 'operation=remove' "$root/packaging/uninstall-deb.sh"
grep -Fq 'rrpk_debconf_purge' "$root/packaging/uninstall-deb.sh"
grep -Fq 'For a full cleanup later: ./toolkit uninstall --purge' "$root/packaging/uninstall-deb.sh"
grep -Fq 'WARNING: Purging will permanently remove the listed RustyRig system configuration files and saved debconf answers.' "$root/packaging/uninstall-deb.sh"
grep -Fq 'Remove this remaining RustyRig configuration? [y/N]' "$root/packaging/uninstall-deb.sh"
# Never claim pacman/DNF/Homebrew have an APT-style purge path.
grep -Fq 'if [[ $family != deb ]]; then' "$root/packaging/manager.sh"
# In particular, do not silently map unsupported purge requests to uninstall.
! test -f "$root/packaging/purge-arch.sh"
! test -f "$root/packaging/purge-rpm.sh"
[[ -x "$root/toolkit" && -L "$root/toolkit.sh" ]]
[[ $(readlink "$root/toolkit.sh") == toolkit ]]
[[ -d "$root/scripts" && ! -e "$root/tools" ]]
# Build scripts exist only under packaging/, not as misleading
# duplicates in the user-facing repository root.
for name in build-debs.sh build-clean-debs.sh build-nopkg.sh \
            build-fedora-x64-qemu.sh build-pi4-deb-qemu_chroot.sh \
            build-win64-cross.sh build-win64-win1x_qemu.sh; do
   test -f "$root/packaging/$name"
   bash -n "$root/packaging/$name"
   test ! -e "$root/$name"
done
grep -Fq 'jobs=4' "$root/packaging/build-debs.sh"
grep -Fq 'jobs=4' "$root/packaging/build-clean-debs.sh"
grep -Fq 'jobs="${RRPK_BUILD_JOBS:-4}"' "$root/packaging/build-nopkg.sh"
! grep -Fq 'make -C "$dir" -k' "$root/packaging/build-nopkg.sh"
# The repair regression must read functions from the moved implementation.
grep -Fq 'packaging/build-debs.sh' "$root/tests/deb-repair.sh"
echo "PASS: rrpk distro detection, wrappers, -j4 defaults and packaging syntax"

# The user-facing root should not accumulate a second set of helper scripts.
for file in "$root"/*.sh; do
   case "${file##*/}" in
      uninstall.sh|toolkit.sh) ;;
      *) echo "FAIL: unexpected root helper: $file" >&2; exit 1 ;;
   esac
done
