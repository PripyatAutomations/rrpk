#!/usr/bin/env bash
# Shared package-manager detection for rrpk frontends. No installation occurs
# while detecting; never fall back to Debian merely because apt exists.
rrpk_package_family() {
   local requested=${RRPK_PACKAGE_FAMILY:-} release=${RRPK_OS_RELEASE:-/etc/os-release}
   local id='' like='' word
   if [[ -n $requested ]]; then
      case "$requested" in
         brew|macos|darwin|homebrew) echo brew; return ;;
         deb|debian|apt) echo deb; return ;;
         arch|pacman) echo arch; return ;;
         rpm|dnf|fedora) echo rpm; return ;;
         *) echo "Unknown RRPK_PACKAGE_FAMILY=$requested" >&2; return 2 ;;
      esac
   fi
   if [[ $(uname -s) == Darwin ]]; then echo brew; return; fi
   if [[ -r $release ]]; then
      # os-release is system-supplied data, not a script we should source.
      id=$(sed -n -E 's/^ID="?([^" ]+)"?$/\1/p' "$release" | head -n1)
      like=$(sed -n -E 's/^ID_LIKE="?([^"]*)"?$/\1/p' "$release" | head -n1)
   fi
   for word in "$id" $like; do
      case "$word" in
         debian|devuan|ubuntu|linuxmint|pop|raspbian|kali|mx|neon) echo deb; return ;;
         arch|manjaro|endeavouros|artix|garuda) echo arch; return ;;
         fedora|rhel|centos|rocky|almalinux|ol) echo rpm; return ;;
      esac
   done
   echo "Unsupported distribution: ID=$id ID_LIKE=$like (set RRPK_PACKAGE_FAMILY=brew|deb|arch|rpm)" >&2
   return 1
}
rrpk_package_dispatch() {
   local action=$1 family script root
   shift
   root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
   family=$(rrpk_package_family) || return
   # Do not assume that identifying a distro guarantees the appropriate
   # manager is installed. In particular openSUSE uses zypper, not DNF.
   local manager
   case "$family" in
      brew) manager=brew ;;
      deb) manager=apt-get ;;
      arch) manager=pacman ;;
      rpm) manager=dnf ;;
   esac
   if ! command -v "$manager" >/dev/null 2>&1; then
      echo "Missing package manager $manager for $family" >&2
      return 1
   fi
   if [[ $action == purge ]]; then
      # Only APT currently has a verified scoped package inventory and a
      # distinct purge operation. Other families must fail without removing
      # packages through an ordinary uninstall fallback.
      if [[ $family != deb ]]; then
         echo "Purge is not yet implemented for $family; no packages were changed." >&2
         return 2
      fi
      echo "rrpk: package family $family, purge" >&2
      exec env RRPK_PURGE=1 bash "$root/packaging/uninstall-deb.sh" "$@"
   fi
   script="$root/packaging/$action-$family.sh"
   if [[ ! -f $script ]]; then
      echo "No $action implementation for package family $family: $script" >&2
      return 1
   fi
   echo "rrpk: package family $family, $action" >&2
   exec bash "$script" "$@"
}
