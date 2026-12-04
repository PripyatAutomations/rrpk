#!/usr/bin/env bash
# Shared package-manager detection for rrpk frontends. No installation occurs
# while detecting; never fall back to Debian merely because apt exists.
rrpk_package_family() {
   local requested=${RRPK_PACKAGE_FAMILY:-} release=${RRPK_OS_RELEASE:-/etc/os-release}
   local id='' like='' word
   if [[ -n $requested ]]; then
      case "$requested" in
         deb|debian|apt) echo deb; return ;;
         arch|pacman) echo arch; return ;;
         rpm|dnf|fedora) echo rpm; return ;;
         *) echo "Unknown RRPK_PACKAGE_FAMILY=$requested" >&2; return 2 ;;
      esac
   fi
   if [[ -r $release ]]; then
      # os-release is system-supplied data, not a script we should source.
      id=$(sed -n -E 's/^ID="?([^" ]+)"?$/\1/p' "$release" | head -n1)
      like=$(sed -n -E 's/^ID_LIKE="?([^"]*)"?$/\1/p' "$release" | head -n1)
   fi
   for word in "$id" $like; do
      case "$word" in
         debian|devuan|ubuntu|linuxmint|pop|raspbian|kali|mx|neon) echo deb; return ;;
         arch|manjaro|endeavouros|artix|garuda) echo arch; return ;;
         fedora|rhel|centos|rocky|almalinux|ol|opensuse|suse) echo rpm; return ;;
      esac
   done
   echo "Unsupported distribution: ID=$id ID_LIKE=$like (set RRPK_PACKAGE_FAMILY=deb|arch|rpm)" >&2
   return 1
}
rrpk_package_dispatch() {
   local action=$1 family script root
   shift
   root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
   family=$(rrpk_package_family) || return
   script="$root/packaging/$action-$family.sh"
   if [[ ! -f $script ]]; then
      echo "No $action implementation for package family $family: $script" >&2
      return 1
   fi
   echo "rrpk: package family $family, $action" >&2
   exec bash "$script" "$@"
}
