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

  ./toolkit.sh menuconfig                    Select build targets/modules (whiptail)
  ./toolkit.sh config-show                   Print saved build plan
  ./toolkit.sh build [--with-server|--with-client|--all] [-j4]
  ./toolkit.sh -b semantic-actions -j8        Shortcut for build
  ./toolkit.sh build -t TAG [-jN]            Select a common tag (strict)
  ./toolkit.sh build -c COLLECTION [-jN]     Select named mixed refs
  ./toolkit.sh -c daily [-jN]                Latest successful daily build (UTC)
  ./toolkit.sh -c release [-jN]              Choose a published release (latest without a terminal)
  ./toolkit.sh -c release-vX.Y.Z [-jN]       Select an exact published release
  ./toolkit.sh build --default-refs [-jN]    Return to remote defaults
  ./toolkit.sh switch -b BRANCH|-t TAG|-c NAME|--default-refs
      Select sources without building; rrpk itself stays on master
  ./toolkit.sh collection list|status|show NAME
  ./toolkit.sh collection save NAME          Save exact current commits
  ./toolkit.sh collection set NAME REPO branch|tag|commit REF
  ./toolkit.sh collection set NAME REPO default
  ./toolkit.sh collection use NAME           Switch without building
  ./toolkit.sh collection delete NAME        Delete a local collection
  ./toolkit.sh clean-build [same options]     Clean Debian chroot packages
  ./toolkit.sh source-build [same options]    Unpackaged source install
  ./toolkit.sh cleanup [same options]         Clean packages and source objects
  ./toolkit.sh distclean [same options]       Same, force a full rebuild next time
  ./toolkit.sh chroot                         Create/update clean Debian chroot
  ./toolkit.sh deps-list [scope options]     Preview only required Debian build SDKs
  ./toolkit.sh test-deps                      Install optional test dependencies
  ./toolkit.sh dev-deps                       Install developer tooling
  ./toolkit.sh fetch [same options]           Fetch source checkouts
  ./toolkit.sh update [same options]          Update source checkouts
  ./toolkit.sh test [--with-testdata]          Run rrpk tests
  ./toolkit.sh indent [--self-test | --check] [--file src/repo/path/file.c]
      Format tracked first-party C files across all local source repos
  ./toolkit.sh restore                        Restore last known-good Debian .debs
  ./toolkit.sh repair-callsign [version]      Repair legacy r31 .deb ownership
  ./toolkit.sh reinstall [same options]       Rebuild and install packages
  ./toolkit.sh install [--with-server|--with-client|--all]
      Offer verified current .debs, or rebuild and install
  ./toolkit.sh uninstall [--with-server|--with-client|--all]
      Remove selected application packages, preserving user state
  ./toolkit.sh source-uninstall              Uninstall unpackaged source build
  ./toolkit.sh daily [--dry-run] [--no-build]
  ./toolkit.sh release [--patch|--minor|--major] [--dry-run] [--no-build]
      Publish a coordinated daily snapshot or release and request Debian bundles
  ./toolkit.sh bundle NAME       Archive the verified local Debian package set
  ./toolkit.sh bump [--patch|--minor|--major] [--dry-run] [--no-release]
      Version-only commits and GitHub releases for source repositories
  ./toolkit.sh push [--dry-run] [--message 'text']
      Commit/push all first-party source working-tree changes
  ./toolkit.sh countlines|codeql|rtl-sdr|debug
  ./toolkit.sh help

User installation commands are ./install-deps.sh, ./reinstall.sh and
./uninstall.sh. Build concurrency defaults to -j4, override with -jN.
Use -l to disable GNU Make load throttling, or -lN to set a limit.
EOF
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
      done ;;
   deps-list) exec bash "$root/packaging/install-deps-deb.sh" --list "$@" ;;
   build)
      family=$(rrpk_package_family)
      case "$family" in
         deb) exec bash "$root/packaging/build-debs.sh" "$@" ;;
         *) echo "Package build is not implemented for $family" >&2; exit 1 ;;
      esac ;;
   clean-build) exec bash "$root/packaging/build-clean-debs.sh" "$@" ;;
   source-build) exec bash "$root/packaging/build-nopkg.sh" "$@" ;;
   cleanup) exec bash "$root/packaging/cleanup.sh" "$@" ;;
   distclean) exec bash "$root/packaging/cleanup.sh" "$@" ;;
   chroot) exec bash "$root/packaging/setup-clean-chroot.sh" "$@" ;;
   test-deps) exec bash "$root/packaging/install-deb-test-deps.sh" "$@" ;;
   dev-deps) exec bash "$root/packaging/dev-deps.sh" "$@" ;;
   fetch) exec bash "$root/tools/fetch-all.sh" "$@" ;;
   switch)
      . "$root/.modules"
      . "$root/.package-scope.sh"
      rrpk_scope_parse "$@" || { rc=$?; [[ $rc == 10 ]] && exit 0; exit "$rc"; }
      [[ -n $RRPK_REF_MODE ]] || { echo "switch requires a reference selection" >&2; exit 2; }
      exec bash "$root/tools/fetch-all.sh" "$@" ;;
   collection|collections) exec bash "$root/tools/collections.sh" "$@" ;;
   update) exec bash "$root/tools/update-all.sh" "$@" ;;
   test) exec bash "$root/tools/test-all.sh" "$@" ;;
   indent) exec bash "$root/tools/indent-all.sh" "$@" ;;
   restore) exec bash "$root/packaging/restore-last-good.sh" "$@" ;;
   repair-callsign) exec bash "$root/hotfix/repair-callsign-overlap.sh" "$@" ;;
   uninstall) rrpk_package_dispatch uninstall "$@" ;;
   source-uninstall) exec bash "$root/packaging/uninstall-nopkg.sh" "$@" ;;
   daily|release) exec bash "$root/tools/publish-collection.sh" "$action" "$@" ;;
   bundle) exec bash "$root/packaging/bundle-debs.sh" "$@" ;;
   bump) exec bash "$root/tools/bump-version.sh" "$@" ;;
   push) exec bash "$root/tools/git-push-all.sh" "$@" ;;
   countlines) exec bash "$root/tools/countlines.sh" "$@" ;;
   codeql) exec bash "$root/tools/codeql-init.sh" "$@" ;;
   rtl-sdr) exec bash "$root/tests/rtlsdr.sh" "$@" ;;
   debug) exec bash "$root/debug/debug-it.sh" "$@" ;;
   *) echo "Unknown toolkit command: $action" >&2; usage >&2; exit 2 ;;
esac
