#!/usr/bin/env bash
# Maintainer-only entry point; avoid presenting distro-specific scripts as
# competing installers at the repository root.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cd "$root"
. "$root/packaging/manager.sh"
usage() {
   cat <<'EOF'
RustyRig rrpk maintainer toolkit

  ./toolkit menuconfig                    Select build targets/modules (whiptail)
  macOS: build/install/reinstall/uninstall use native Homebrew; no sudo.
  ./toolkit config-show                   Print saved build plan
  ./toolkit build [--with-server|--with-client|--all] [-j4]
  ./toolkit -b semantic-actions -j8        Shortcut for build
  ./toolkit build -t TAG [-jN]            Select a common tag (strict)
  ./toolkit build -c COLLECTION [-jN]     Select named mixed refs
  ./toolkit -c daily [-jN]                Latest successful daily build (UTC)
  ./toolkit -c release [-jN]              Choose a published release (latest without a terminal)
  ./toolkit -c release-vX.Y.Z [-jN]       Select an exact published release
  ./toolkit build --default-refs [-jN]    Return to remote defaults
  ./toolkit switch -b BRANCH|-t TAG|-c NAME|--default-refs
      Select sources without building; rrpk itself stays on master
  ./toolkit collection list|status|show NAME
  ./toolkit collection save NAME          Save exact current commits
  ./toolkit collection set NAME REPO branch|tag|commit REF
  ./toolkit collection set NAME REPO default
  ./toolkit collection use NAME           Switch without building
  ./toolkit collection delete NAME        Delete a local collection
  ./toolkit clean-build [same options]     Clean Debian chroot packages
  ./toolkit source-build [same options]    Unpackaged source install
  ./toolkit cleanup [same options]         Clean packages and source objects
  ./toolkit distclean [same options]       Same, force a full rebuild next time
  ./toolkit chroot                         Create/update clean Debian chroot
  ./toolkit deps-list [scope options]     Preview only required Debian build SDKs
  ./toolkit test-deps                      Install optional test dependencies
  ./toolkit dev-deps                       Install developer tooling
  ./toolkit fetch [same options]           Fetch source checkouts
  ./toolkit update [same options]          Update source checkouts
  ./toolkit test [--with-testdata]          Run rrpk tests
  ./toolkit indent [--self-test | --check] [--file src/repo/path/file.c]
      Format tracked first-party C files across all local source repos
  ./toolkit restore                        Restore last known-good Debian .debs
  ./toolkit repair-callsign [version]      Repair legacy r31 .deb ownership
  ./toolkit reinstall [same options]       Rebuild and install packages
  ./toolkit install [--with-server|--with-client|--all]
      Offer verified current .debs, or rebuild and install
  ./toolkit uninstall [--with-server|--with-client|--all]
      Remove selected application packages, preserving user state
  ./toolkit source-uninstall              Uninstall unpackaged source build
  ./toolkit daily [--dry-run] [--no-build]
  ./toolkit release [--patch|--minor|--major] [--dry-run] [--no-build]
      Publish a coordinated daily snapshot or release and request Debian bundles
  ./toolkit bundle NAME       Archive the verified local Debian package set
  ./toolkit bump [--patch|--minor|--major] [--dry-run] [--no-release]
      Version-only commits and GitHub releases for source repositories
  ./toolkit push [--dry-run] [--message 'text']
      Commit/push all first-party source working-tree changes
  ./toolkit countlines|codeql|rtl-sdr|debug
  ./toolkit help

User installation commands are ./install-deps.sh, ./reinstall.sh and
./uninstall.sh. Build concurrency defaults to -j4, override with -jN.
Use -l to disable GNU Make load throttling, or -lN to set a limit.
EOF
}
# Building requires an explicit saved selection. CI uses historical defaults.
rrpk_toolkit_require_menuconfig() {
   local conf=${RRPK_CONFIG_FILE:-$root/.rrpk-build.conf}
   if [[ -f $conf && -r $conf ]]; then
      return 0
   fi
   if [[ ${CI:-} == true || ${RRPK_CI_EPHEMERAL:-0} == 1 || ${RRPK_ALLOW_UNCONFIGURED:-0} == 1 ]]; then
      return 0
   fi
   echo 'RustyRig build configuration has not been saved yet.' >&2
   echo 'Before building, run: ./toolkit menuconfig' >&2
   echo 'Then retry your build command.' >&2
   return 2
}
if [[ ${0##*/} == reinstall.sh ]]; then
   action=reinstall
else
   action=${1:-help}
case "$action" in
   -b|-t|-c|--branch|--branch=*|--tag|--tag=*|--collection|--collection=*|--default-refs|-j*|--jobs|--jobs=*|-l*|--load-average|--load-average=*|--max-load|--max-load=*|--all|--with-server|--with-client)
      action=build ;;
   *) [[ $# -eq 0 ]] || shift ;;
esac
fi
case "$action" in
   build|reinstall|install|clean-build|source-build)
      rrpk_toolkit_require_menuconfig || exit $? ;;
esac
case "$action" in
   reinstall) rrpk_package_dispatch reinstall "$@" ;;
   install) rrpk_package_dispatch install "$@" ;;
   help|-h|--help) usage ;;
   menuconfig) exec bash "$root/packaging/menuconfig.sh" "$@" ;;
   config-show)
      . "$root/packaging/build-config.sh"
      rrpk_config_load
      printf 'Config: %s\n' "$(rrpk_config_path)"
      for key in $(rrpk_config_keys); do
         var="RRPK_CFG_$key"
         printf '  %-24s %s\n' "$key" "${!var}"
      done
      if ! rrpk_config_require_buildable; then
         echo 'Saved as a future v2.0 plan; current builds require FWDSP.' >&2
      fi ;;
   deps-list)
      family=$(rrpk_package_family)
      case "$family" in
         brew) exec bash "$root/packaging/install-deps-brew.sh" --list-missing "$@" ;;
         deb) exec bash "$root/packaging/install-deps-deb.sh" --list "$@" ;;
         *) echo "Dependency preview not implemented for $family" >&2; exit 2 ;;
      esac ;;
   build)
      family=$(rrpk_package_family)
      case "$family" in
         brew) exec bash "$root/scripts/macos/toolkit-build.sh" "$@" ;;
         deb) exec bash "$root/packaging/build-debs.sh" "$@" ;;
         *) echo "Package build is not implemented for $family" >&2; exit 1 ;;
      esac ;;
   clean-build)
      if [[ $(rrpk_package_family) == brew ]]; then
         work=${RRPK_MACOS_WORK:-"$root/build/macos"}
         rm -rf -- "$work/prefix"
         exec bash "$root/scripts/macos/toolkit-build.sh" "$@"
      fi
      exec bash "$root/packaging/build-clean-debs.sh" "$@" ;;
   source-build)
      if [[ $(rrpk_package_family) == brew ]]; then
         exec bash "$root/scripts/macos/toolkit-build.sh" "$@"
      fi
      exec bash "$root/packaging/build-nopkg.sh" "$@" ;;
   cleanup|distclean)
      if [[ $(rrpk_package_family) == brew ]]; then
         work=${RRPK_MACOS_WORK:-"$root/build/macos"}
         # Retain checked-out sources and user's Homebrew installation.
         rm -rf -- "$work/prefix" "$work/homebrew"
         echo "Cleared temporary native build staging; sources and Homebrew keg preserved."
         exit 0
      fi
      exec bash "$root/packaging/cleanup.sh" "$@" ;;
   chroot) exec bash "$root/packaging/setup-clean-chroot.sh" "$@" ;;
   test-deps|dev-deps)
      if [[ $(rrpk_package_family) == brew ]]; then
         exec bash "$root/packaging/install-deps-brew.sh" "$@"
      fi
      if [[ $action == test-deps ]]; then
         exec bash "$root/packaging/install-deb-test-deps.sh" "$@"
      fi
      exec bash "$root/packaging/dev-deps.sh" "$@" ;;
   fetch) exec bash "$root/scripts/fetch-all.sh" "$@" ;;
   switch)
      . "$root/.modules"
      . "$root/.package-scope.sh"
      rrpk_scope_parse "$@" || { rc=$?; [[ $rc == 10 ]] && exit 0; exit "$rc"; }
      [[ -n $RRPK_REF_MODE ]] || { echo "switch requires a reference selection" >&2; exit 2; }
      exec bash "$root/scripts/fetch-all.sh" "$@" ;;
   collection|collections) exec bash "$root/scripts/collections.sh" "$@" ;;
   update) exec bash "$root/scripts/update-all.sh" "$@" ;;
   test) exec bash "$root/scripts/test-all.sh" "$@" ;;
   indent) exec bash "$root/scripts/indent-all.sh" "$@" ;;
   restore) exec bash "$root/packaging/restore-last-good.sh" "$@" ;;
   repair-callsign) exec bash "$root/hotfix/repair-callsign-overlap.sh" "$@" ;;
   uninstall) rrpk_package_dispatch uninstall "$@" ;;
   source-uninstall) exec bash "$root/packaging/uninstall-nopkg.sh" "$@" ;;
   daily|release) exec bash "$root/scripts/publish-collection.sh" "$action" "$@" ;;
   bundle)
      if [[ $(rrpk_package_family) == brew ]]; then
         exec bash "$root/scripts/macos/formula-local.sh" "${1:-both}"
      fi
      exec bash "$root/packaging/bundle-debs.sh" "$@" ;;
   bump) exec bash "$root/scripts/bump-version.sh" "$@" ;;
   push) exec bash "$root/scripts/git-push-all.sh" "$@" ;;
   countlines) exec bash "$root/scripts/countlines.sh" "$@" ;;
   codeql) exec bash "$root/scripts/codeql-init.sh" "$@" ;;
   rtl-sdr) exec bash "$root/tests/rtlsdr.sh" "$@" ;;
   debug) exec bash "$root/debug/debug-it.sh" "$@" ;;
   *) echo "Unknown toolkit command: $action" >&2; usage >&2; exit 2 ;;
esac
