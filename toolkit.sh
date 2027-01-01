#!/usr/bin/env bash
# Maintainer-only entry point; avoid presenting distro-specific scripts as
# competing installers at the repository root.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cd "$root"
. "$root/packaging/manager.sh"
usage() {
   cat <<'EOF'
RustyRig Packaging Toolkit (rrpk)
=================================

GETTING STARTED
  ./toolkit install               Guided first run: configure, dependencies,
                                  build and install with explicit approval.
  ./toolkit menuconfig            Change your components/source selection.
  ./toolkit config                Plain-text prompts (no whiptail required).
  ./toolkit plan                  Preview the saved build selection.

  Run ./toolkit install again to resume after an interrupted setup.
  No packages are removed automatically. Installation requiring root or
  package removals is confirmed before proceeding.
  Debian/Devuan use DEB, Fedora uses RPM, and macOS uses Homebrew.
  Some platform-specific features and packaging remain experimental.

BUILD & INSTALL
  build [-jN]                   Build selected packages (Debian also installs).\n  build --package NAME [-jN]     Build/install just NAME and its prerequisites.\n  build --package NAME --with-dependants [-jN]\n                                Also rebuild affected reverse dependencies.
  modules [-jN]                 Build/install all patchbay module packages.
  -c dev modules [-jN]          Short form for development patchbay rebuild.
  reinstall [-jN]               Build and install the saved selection.
  install [-jN]                 Guided setup, dependency check, build/install.
  uninstall                     Remove RustyRig packages; preserve configuration.\n  uninstall --purge             Also purge conffiles and leftover debconf answers.
  purge                         Purge selected packages and system conffiles (where supported).
  win64-deps                    Install Linux MinGW-w64/NSIS tools or MSYS2 UCRT64 SDK.
  win64-build                   Build native Win64 client on MSYS2 UCRT64.
  win64-installer               Create NSIS EXE from a validated Win64 stage.
  clean-build [-jN]            Build in a clean Debian environment.
  source-build [-jN]           Build/install directly from source.
  source-uninstall              Uninstall direct-from-source build.
  restore                       Restore last known-good Debian packages.

CONFIGURE & DEPENDENCIES
  menuconfig                    Full-screen whiptail configuration menu.
  config                        Prompt-based configuration using plain terminal text.
  config-show                   Show individual saved feature switches.
  plan                          Show selected sources and Debian profiles.
  deps-list                     Preview selected build dependencies.
  install-deps                  Install selected build dependencies.
  test-deps                     Install optional testing dependencies.
  optional-list                 Show selected optional Recommends/Suggests packages.
  install-optionals             Review and install selected optional packages.
  dev-deps                      Install developer tools.

SOURCE SELECTION
  fetch                         Fetch selected repositories.
  update                        Update selected source repositories.
  switch -b BRANCH              Switch sources without building.
  switch -t TAG                 Select a common tag without building.
  switch -c COLLECTION          Use saved/published source references.
  switch --default-refs         Restore upstream default branches.
  build -b BRANCH               Build from a named branch.
  build -t TAG                  Build a common tag.
  build -c COLLECTION           Build dev, daily, release or a pinned version.
  collection list|status        Browse locally saved collections.
  collection show NAME          Inspect a collection.
  collection save NAME          Save current exact source commits.
  collection set NAME             Select the saved build collection (menuconfig parity).
  collection set NAME REPO branch|tag|commit REF
  collection set NAME REPO default
  collection use NAME           Switch to a collection without building.
  collection delete NAME        Delete a local collection.

TESTS & MAINTENANCE
  test [--with-testdata]        Run project test suite.
  indent [--check|--self-test]  Format/check tracked first-party C sources.
  clean|cleanup                 Clean packages and build objects.
  distclean                     Force a full rebuild next time.
  chroot                        Create/update clean Debian build chroot.
  repair-callsign [version]     Repair legacy r31 package ownership.
  countlines | codeql | rtl-sdr | debug

RELEASES (MAINTAINERS)
  daily [--dry-run] [--no-build]
  release [--patch|--minor|--major] [--dry-run] [--no-build]
  release-all                   Show all-platform release workflow URL.
  bundle NAME                   Package verified local DEB/RPM artifacts.
  bump [--patch|--minor|--major] [--dry-run] [--no-release]
  push [--dry-run] [--message 'text']

COMMON OPTIONS
  Targets are normally set by menuconfig, not command-line flags.
  Old --with-* / --all flags ask interactive users to use menuconfig.
  CI retains temporary compatibility for existing automated workflows.
  -jN      Override saved compiler jobs (new configurations default to available CPUs).
  -l       Override saved load throttle: unlimited; -lN sets a load limit.
  -b/-t/-c Branch, tag or named collection; --default-refs resets refs.

  Development: ./toolkit -c dev modules (tracks remote main/master).
  Pre-release:  ./toolkit -c v1.2.1-pre modules (moving source branches).
  Release snapshots: ./toolkit -c v1.2.0 -j8 (immutable source pins).
  More: README.txt | NEEDS-TESTING | ./toolkit help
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
   if [[ $action == reinstall ]]; then
      echo 'No saved configuration; opening interactive configuration before package build.' >&2
      # Let menuconfig.sh validate its actual /dev/tty dimensions.
      # tput can report 0 or stale dimensions from redirected wrappers.
      if command -v whiptail >/dev/null 2>&1 &&
         [[ -n ${TERM:-} && ${TERM:-dumb} != dumb ]] &&
         (: </dev/tty >/dev/tty) 2>/dev/null; then
         bash "$root/packaging/menuconfig.sh" || return $?
      else
         bash "$root/packaging/config-prompts.sh" || return $?
      fi
      [[ -f $conf && -r $conf ]] || {
         echo 'Configuration was not saved; refusing installation.' >&2
         return 2
      }
      return 0
   fi
   echo 'No build selection. Run ./toolkit config (or ./toolkit menuconfig) first.' >&2
   return 2
}
if [[ ${0##*/} == reinstall.sh ]]; then
   action=reinstall
else
   # A source selection may precede the action: -c v1.2.1-pre update.
   # Parse *leading* options, preserving them for the selected action.
   # Never interpret the value of -c/-b/-t/-j as an action.
   rrpk_leading=()
   while (($#)); do
      case "$1" in
         -b|-t|-c|--branch|--tag|--collection|-j|--jobs)
            if (($# < 2)); then
               printf 'Missing value after %s\n' "$1" >&2
               exit 2
            fi
            rrpk_leading+=("$1" "$2")
            shift 2 ;;
         -l|--load-average|--max-load)
            rrpk_leading+=("$1")
            shift
            if (($#)) && [[ $1 =~ ^[0-9]+([.][0-9]+)?$ ]]; then
               rrpk_leading+=("$1")
               shift
            fi ;;
         --branch=*|--tag=*|--collection=*|--default-refs|-j[0-9]*|--jobs=*|-l[0-9]*|--load-average=*|--max-load=*|--all|--with-server|--with-client)
            rrpk_leading+=("$1")
            shift ;;
         -*)
            # Let the action's own argument parser reject unknown options.
            rrpk_leading+=("$1")
            shift ;;
         *)
            break ;;
      esac
   done
   if (($#)); then
      action=$1
      shift
   elif (("${#rrpk_leading[@]}")); then
      action=build
   else
      action=help
   fi
   set -- "${rrpk_leading[@]}" "$@"
fi
# The short command works both as "toolkit modules -c dev" and
# "toolkit -c dev modules". Do not rewrite a collection/branch/tag argument
# named "modules"; that is a source ref value, not a command.
if [[ $action == modules ]]; then
   action=build
   set -- --package librustyrig-patchbay "$@"
elif [[ $action == build ]]; then
   args=() expect_ref_value=0
   for arg in "$@"; do
      if ((expect_ref_value)); then
         args+=("$arg")
         expect_ref_value=0
         continue
      fi
      case "$arg" in
         -c|-b|-t|--collection|--branch|--tag)
            args+=("$arg")
            expect_ref_value=1 ;;
         modules)
            args+=(--package librustyrig-patchbay) ;;
         *) args+=("$arg") ;;
      esac
   done
   set -- "${args[@]}"
fi
# Reject old target selectors consistently across all platform dispatchers.
# Automated CI retains its historical explicit scopes during migration.
if [[ ${CI:-} != true && ${RRPK_ALLOW_LEGACY_SCOPE:-0} != 1 ]]; then
   for option in "$@"; do
      case "$option" in
         --with-server|--with-client|--all)
            printf 'The %s option is obsolete. Please use ./toolkit menuconfig instead.\n' "$option" >&2
            echo 'Then rerun the same command without that option.' >&2
            exit 2 ;;
      esac
   done
fi
case "$action" in
   build|reinstall|clean-build|source-build)
      rrpk_toolkit_require_menuconfig || exit $? ;;
esac
case "$action" in
   install-deps)
      . "$root/packaging/sudo-consent.sh"
      if [[ $(rrpk_package_family) != brew ]]; then
         rrpk_sudo_consent 'installing build dependencies' || exit $?
      fi
      exec bash "$root/scripts/install-deps.sh" "$@" ;;
   reinstall)
      . "$root/packaging/sudo-consent.sh"
      if [[ $(rrpk_package_family) != brew ]]; then
         rrpk_sudo_consent 'rebuilding and reinstalling RustyRig' || exit $?
      fi
      rrpk_package_dispatch reinstall "$@" ;;
   install)
      exec bash "$root/packaging/first-run.sh" "$@" ;;
   help|-h|--help) usage ;;
   menuconfig)
      # The menu reads the real controlling tty with stty and sizes its
      # dialogs accordingly. Do not preempt it using tput's possibly stale
      # dimensions (or an arbitrarily larger minimum).
      if ! command -v whiptail >/dev/null 2>&1; then
         echo 'whiptail unavailable; using plain-text configuration.' >&2
         echo 'Install whiptail (libnewt) for the full-screen menu.' >&2
         exec bash "$root/packaging/config-prompts.sh" "$@"
      fi
      if [[ -z ${TERM:-} || ${TERM:-dumb} == dumb ]] ||
         ! (: </dev/tty >/dev/tty) 2>/dev/null; then
         echo 'No usable interactive terminal; using plain-text configuration.' >&2
         exec bash "$root/packaging/config-prompts.sh" "$@"
      fi
      exec bash "$root/packaging/menuconfig.sh" "$@" ;;
   config) exec bash "$root/packaging/config-prompts.sh" "$@" ;;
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
   plan)
      . "$root/.modules"
      . "$root/.package-scope.sh"
      rrpk_scope_parse "$@" || { rc=$?; [[ $rc == 10 ]] && exit 0; exit "$rc"; }
      rrpk_config_require_buildable || exit $?
      echo "Saved selection: $(rrpk_config_path)"
      printf 'Targets: %s\n' "$RRPK_SCOPE"
      printf 'Audio backends: %s\n' "$RRPK_AUDIO_BACKENDS"
      echo "Build order (Debian dependency layers):"
      while IFS= read -r module; do
         [[ -n $module ]] || continue
         wave=$(bash -c '. packaging/build-schedule.sh; rrpk_schedule_wave "$1"' _ "$module") || exit $?
         profiles=$(rrpk_module_build_profiles "$module")
         printf '  wave %s  %-23s %s\n' "$wave" "$module" "${profiles:-default}"
      done < <(rrpk_selected_build_modules)
      echo "Optional add-on source packages (when packaging exists):"
      while IFS= read -r module; do
         [[ -n $module ]] || continue
         printf '  %s\n' "$module"
      done < <(rrpk_config_optional_modules)
      echo "Build dependencies: ./toolkit deps-list"
      ;;
   optional-list)
       exec bash "$root/packaging/optional-packages.sh" --list ;;
   install-optionals)
       exec bash "$root/packaging/optional-packages.sh" --install ;;
   deps-list)
      family=$(rrpk_package_family)
      case "$family" in
         brew) exec bash "$root/packaging/install-deps-brew.sh" --list-missing "$@" ;;
         deb) exec bash "$root/packaging/install-deps-deb.sh" --list "$@" ;;
         rpm) exec bash "$root/packaging/install-deps-rpm.sh" --list "$@" ;;
         *) echo "Dependency preview not implemented for $family" >&2; exit 2 ;;
      esac ;;
   release-all)
      echo "Run the 'Release all platforms' GitHub Actions workflow with an existing pinned release tag."
      echo "If Debian was already published, select reuse_published_debian to verify it without rebuilding."
      echo "https://github.com/PripyatAutomations/rrpk/actions/workflows/release-all-platforms.yml" ;;
   build)
      family=$(rrpk_package_family)
      case "$family" in
         brew) exec bash "$root/scripts/macos/toolkit-build.sh" "$@" ;;
         deb) exec bash "$root/packaging/build-debs.sh" "$@" ;;
         rpm) exec bash "$root/packaging/build-rpms.sh" "$@" ;;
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
   clean|cleanup|distclean)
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
   uninstall|purge)
      . "$root/packaging/sudo-consent.sh"
      # Default to apt remove: conffiles, debconf and personal state remain.
      # Only --purge or the explicit purge action authorizes a full purge.
      uninstall_purge=0
      uninstall_args=()
      for option in "$@"; do
         case "$option" in
            --purge) uninstall_purge=1 ;;
            *) uninstall_args+=("$option") ;;
         esac
      done
      [[ $action != purge ]] || uninstall_purge=1
      family=$(rrpk_package_family) || exit $?
      if [[ $family != deb && $uninstall_purge == 1 ]]; then
         echo 'Purge is supported only for Debian/Devuan package cleanup.' >&2
         exit 2
      fi
      if [[ $family != brew ]]; then
         if ((uninstall_purge)); then
            rrpk_sudo_consent 'purging RustyRig packages and system conffiles' || exit $?
         else
            rrpk_sudo_consent 'removing RustyRig packages (keeping configuration)' || exit $?
         fi
      fi
      if [[ $family == deb ]]; then
         if ((uninstall_purge)); then
            rrpk_package_dispatch purge "${uninstall_args[@]}"
         else
            rrpk_package_dispatch uninstall "${uninstall_args[@]}"
         fi
      else
         rrpk_package_dispatch "$action" "${uninstall_args[@]}"
      fi ;;
   win64-deps) exec bash "$root/packaging/windows/install-cross-deps.sh" "$@" ;;
   win64-build) exec bash "$root/packaging/build-win64-cross.sh" "$@" ;;
   win64-installer) exec bash "$root/packaging/windows/installer.sh" "$@" ;;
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
