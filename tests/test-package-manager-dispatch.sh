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
for action in install-deps reinstall uninstall; do
   test -f "$root/$action.sh"
   bash -n "$root/$action.sh"
   case "$action" in
      install-deps) test -f "$root/packaging/install-deps-deb.sh" ;;
      reinstall) test -f "$root/packaging/reinstall-deb.sh" ;;
      uninstall) test -f "$root/packaging/uninstall-deb.sh" ;;
   esac
done
for script in "$root"/packaging/*.sh; do
   bash -n "$script"
done
echo "PASS: rrpk distro detection, wrappers and packaging syntax"
