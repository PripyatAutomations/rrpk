# rrpk package-manager scripts

Run the portable frontends from the **rrpk repository root**:

```sh
./toolkit install-deps --with-server --headless-audio
./toolkit reinstall --with-server -j4
./toolkit uninstall --with-client
./toolkit purge                    # selected packages + system conffiles (APT)
```

`./toolkit install-deps`, `./toolkit reinstall` and `./toolkit uninstall` determine the
package family from `/etc/os-release`, verify the matching package-manager
executable exists, then dispatch to the scripts in this directory.
Supported package managers: APT (Debian, Devuan, Ubuntu derivatives), pacman
(Arch derivatives) and DNF (Fedora/RHEL derivatives). Override detection
only when necessary with `RRPK_PACKAGE_FAMILY=deb|arch|rpm`.
Unknown distros are rejected rather than silently treated as Debian.

The Debian family currently implements all three operations. Arch/RPM
dependency installers delegate to the profile-aware source dependency
installer in `src/rustyrig-fw`; package-based reinstall and uninstall
routines for those families are **not implemented yet**. Those requests
fail with a clear message rather than running an inappropriate operation.
Windows/QEMU build placeholders also explicitly fail until implemented.

`./toolkit purge` uses the same saved menuconfig scope as `uninstall` and
runs `apt-get purge` on matching RustyRig packages, including packages in
`config-files` state left by an earlier uninstall. APT shows its normal
dependency/removal confirmation; no automatic `autoremove` is performed.
This deletes package-managed conffiles but **does not** recursively delete
per-user settings or databases. On pacman, DNF or Homebrew it currently
fails without changing anything: their different config-cleanup semantics
must be implemented with explicit package inventory and scope checks, not
silently mapped to ordinary removal.

Build helpers live here too:

- `build-debs.sh`: dependency-ordered Debian build **and** package installation.
- `build-clean-debs.sh`: clean-chroot Debian build.
- `build-nopkg.sh`: dependency-ordered source build and untracked install.
- `build-*.sh`: platform-specific build targets (only where implemented).
- `cleanup.sh`, `setup-clean-chroot.sh`, `install-deb-test-deps.sh`
  and `dev-deps.sh`: packaging maintenance/dependency helpers.

The scripts change into rrpk's root before resolving `src/`, `deb/`,
`.modules`, `.package-scope.sh` and other shared inputs. The user-facing repository root does not duplicate build scripts. Use
`./toolkit` for maintainer operations, or invoke the explicit script
from `packaging/` when working on the packager.

**Compilation defaults to `-j4`.** Use `-jN`, `-j N` or
`--jobs=N` with the existing scope parser to override where supported;
for Debian, `DEB_BUILD_OPTIONS=parallel=N` also works. This setting
limits compilation only, not APT/dpkg package-manager operations. Install
steps remain dependency-ordered; do not run multiple source-package builds
against the same checkout concurrently.

The Debian `reinstall` path preserves the last-known-good packages,
does not uninstall the opposite client/server family, and retains the
existing `--all`, `--with-server`, `--with-client`, test-data and
audio-backend selectors.

Validate the dispatcher and wrapper syntax without installing software:

```sh
bash tests/test-package-manager-dispatch.sh
bash tests/deb-repair.sh
```

Run `./toolkit --help` from rrpk root for the maintainer command list.

The per-distro build entry point for maintainers is `./toolkit build`;
there are no top-level `build-*` script aliases.

Other packaging maintenance belongs in this directory too:
`restore-last-good.sh` and `uninstall-nopkg.sh`; the one-off r31 fix remains
in `hotfix/repair-callsign-overlap.sh`.
Invoke them through `./toolkit restore|repair-callsign|source-uninstall`.
Old root-level package-specific wrappers are intentionally absent.

Source-management and maintenance utilities are in `scripts/` and can be
invoked through `./toolkit fetch|update|test|bump|push|countlines`.

Detailed packaging references: [scopes](../doc/PACKAGE-SCOPES.md),
[clean builds](../doc/CLEAN-BUILDS.md), [rollback](../doc/LAST-GOOD.md).
