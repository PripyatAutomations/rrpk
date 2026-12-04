RustyRig Remote Packaging Kit (rrpk)
==================================

For users: run these commands from the rrpk directory.

  ./install-deps.sh                    Install required build dependencies
  ./reinstall.sh --all                 Build and install all packages
  ./reinstall.sh --with-server -j4     Server plus required dependencies
  ./reinstall.sh --with-client -j4     GTK/TUI client plus dependencies
  ./uninstall.sh --with-client         Remove client applications, keep shared SDKs

The frontends detect your distribution from /etc/os-release. Debian/Devuan
APT package building, reinstalling and uninstalling are supported.
Arch/pacman and Fedora/DNF build-dependency installation is supported;
package reinstall/removal on those platforms is not yet implemented.

For maintainers:

  ./toolkit.sh --help
  ./toolkit.sh build --with-server -j4
  ./toolkit.sh clean-build --all -j4
  ./toolkit.sh cleanup --with-client
  ./toolkit.sh update --all

All build-*, package-manager and packaging-maintenance implementations live
in packaging/, not the repository root. Compilation defaults to -j4; pass
-jN to override. Build individual source projects in dependency order, not
concurrently against a shared checkout.

See packaging/README.md, PACKAGE-SCOPES.md, CLEAN-BUILDS.md and LAST-GOOD.md.

Utility scripts (source fetch/update/test, release management and diagnostics)
are located in tools/. Use ./toolkit.sh help to find them.
