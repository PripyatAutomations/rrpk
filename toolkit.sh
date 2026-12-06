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

  ./toolkit.sh build [--with-server|--with-client|--all] [-j4]
  ./toolkit.sh clean-build [same options]     Clean Debian chroot packages
  ./toolkit.sh source-build [same options]    Unpackaged source install
  ./toolkit.sh cleanup [same options]         Clean packages and source objects
  ./toolkit.sh distclean [same options]       Same, force a full rebuild next time
  ./toolkit.sh chroot                         Create/update clean Debian chroot
  ./toolkit.sh test-deps                      Install optional test dependencies
  ./toolkit.sh dev-deps                       Install developer tooling
  ./toolkit.sh fetch [same options]           Fetch source checkouts
  ./toolkit.sh update [same options]          Update source checkouts
  ./toolkit.sh test [--with-testdata]          Run rrpk tests
  ./toolkit.sh indent [--self-test | --check] [--file src/repo/path/file.c]
      Format tracked first-party C files across all local source repos
  ./toolkit.sh restore                        Restore last known-good Debian .debs
  ./toolkit.sh repair-callsign [version]      Repair legacy r31 .deb ownership
  ./toolkit.sh source-uninstall              Uninstall unpackaged source build
  ./toolkit.sh bump [--patch|--minor|--major] [--dry-run] [--no-release]
      Version-only commits and GitHub releases for source repositories
  ./toolkit.sh push [--dry-run] [--message 'text']
      Commit/push all first-party source working-tree changes
  ./toolkit.sh countlines|codeql|rtl-sdr|debug
  ./toolkit.sh help

User installation commands are ./install-deps.sh, ./reinstall.sh and
./uninstall.sh. Build concurrency defaults to -j4, override with -jN.
EOF
}
action=${1:-help}
[[ $# -eq 0 ]] || shift
case "$action" in
   help|-h|--help) usage ;;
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
   update) exec bash "$root/tools/update-all.sh" "$@" ;;
   test) exec bash "$root/tools/test-all.sh" "$@" ;;
   indent) exec bash "$root/tools/indent-all.sh" "$@" ;;
   restore) exec bash "$root/packaging/restore-last-good.sh" "$@" ;;
   repair-callsign) exec bash "$root/hotfix/repair-callsign-overlap.sh" "$@" ;;
   source-uninstall) exec bash "$root/packaging/uninstall-nopkg.sh" "$@" ;;
   bump) exec bash "$root/tools/bump-version.sh" "$@" ;;
   push) exec bash "$root/tools/git-push-all.sh" "$@" ;;
   countlines) exec bash "$root/tools/countlines.sh" "$@" ;;
   codeql) exec bash "$root/tools/codeql-init.sh" "$@" ;;
   rtl-sdr) exec bash "$root/tests/rtlsdr.sh" "$@" ;;
   debug) exec bash "$root/debug/debug-it.sh" "$@" ;;
   *) echo "Unknown toolkit command: $action" >&2; usage >&2; exit 2 ;;
esac
