# Scoped Debian package builds

All rrpk helper scripts accept the same selectors (without a saved `menuconfig` plan, no option means `--all`):

| Option | Application packages |
| --- | --- |
| `--all` | Server, client, and their shared dependencies |
| `--with-server` | `rustyrig-server*`, plus shared libraries, common, fwdsp, bridge and applicable modems |
| `--with-client` | `rustyrig-client*`, `gmatrix`, plus shared libraries, common, fwdsp, bridge and applicable modems |
| `--with-testdata` | Opt into fetching/building/installing `rustyrig-testdata` alongside whichever application scope was selected |

Both `--with-server --with-client` also mean `--all`. Unknown options fail.

```sh
./packaging/build-debs.sh --with-client
./reinstall.sh --with-server
sudo ./install-deps.sh --with-client
./packaging/cleanup.sh --with-client
./toolkit update --with-server
./uninstall.sh --with-client
bash tests/test-package-scope.sh
```

## Important safety details

* `packaging/build-debs.sh` compiles and installs the selected binary package family; `rustyrig-fw` uses Debian binary-package build profiles to avoid generating the other side. Shared source trees and supporting packages are still built.
* `reinstall.sh` cleans and rebuilds. `packaging/build-debs.sh` already installs the new `.deb` files, so reinstall **does not uninstall** the other side or remove shared libraries.
* Scoped `packaging/cleanup.sh` preserves `deb/` binaries from the opposite side (though source build objects are shared and must be cleaned before rebuilding).
* `uninstall.sh` removes only explicitly selected application packages. It never uses `apt remove librustyaxe1`: that can remove unrelated products. Shared dependencies can be managed with APT separately.
* `scripts/update-all.sh` updates every source directory, because client and server use the same shared source trees.
* Dependency installation derives external `Build-Depends` from **only the selected source packages**, respecting Debian build profiles. Internal SDKs are built in dependency order rather than fetched from APT; use `./toolkit deps-list` to preview requests without installing anything.

The build script uses the Debian profile `pkg.rustyrig.server-only` for `--with-server` and `pkg.rustyrig.client-only` for `--with-client`. These profiles are scoped to `rustyrig-fw`; the other source packages still build as dependencies in the order defined by `.modules`.

## Additional source repositories

The optional **production** source is
[rustyrig-modems-gpl3](https://github.com/PripyatAutomations/rustyrig-modems-gpl3).
`./toolkit fetch`, `./toolkit update` and `./packaging/build-debs.sh` fetch,
build and install its separately licensed workers by default because users
can select those modems without ever installing test recordings.

**The large test-only repository is NOT a production prerequisite.**
[rustyrig-testdata](https://github.com/PripyatAutomations/rustyrig-testdata)
is deliberately excluded from normal source downloads, builds and package
installs. To opt into the recording fixtures, add `--with-testdata`:

```sh
./toolkit fetch --with-testdata
./toolkit update --with-testdata
./packaging/build-debs.sh --all --with-testdata
./reinstall.sh --with-client --with-testdata
./packaging/build-nopkg.sh --with-testdata
./toolkit test --with-testdata
```

With no flag, ordinary decoder unit tests remain self-contained.
Only the integration checks that use the optional recording generator
are skipped until `rustyrig-testdata` has been installed, or a sibling
checkout is present. The optional generator is installed at
`/usr/share/rustyrig/testdata/tools/generate-modem-testdata.py`.

`rrpk` only attempts to build a standalone source package if its
`Makefile`, `debian/control` and `debian/changelog` are present.
It does not treat a license-only repository as a buildable module.
Unpackaged builds install only the production add-on unless explicitly
given `--with-testdata`. Scoped cleanup also leaves testdata alone
without the flag.

```sh
./toolkit fetch
./toolkit update
bash tests/optional-repos.sh
```

## Menu-based build selection

Run `./toolkit menuconfig` from rrpk's root. It uses `whiptail`
(the lightweight **libnewt** checklist frontend also used by Debian's
debconf dialog UI). Install `whiptail` only if you want the interactive
menu; automated and noninteractive builds **do not** require it.

Four small pages select **server/client/ESP32 target**, **shared and
standalone optional modules**, **server plugins**, and **client plugins**.
Server and client pages are hidden unless their target is checked. Checklists
only save a local `.rrpk-build.conf` file, ignored by Git; they do not
modify `src/rustyrig-fw/config`, application runtime JSON, or upstream
package metadata. Inspect current choices with `./toolkit config-show`.

```sh
./toolkit menuconfig                 # prompts for missing sources and SDKs
./toolkit build -j4                  # build once setup is complete
```

The menu is now a guided setup flow: before the checklists, it checks for
missing source checkouts and offers to fetch them (without updating any
existing clone). After you select features, it checks again for newly
enabled repositories, saves your configuration, and restores the terminal
**before** any shell command, package preview or sudo prompt.

On Debian-family systems, rrpk resolves the selected source packages'
Build-Depends and simulates APT to show **only packages that would be
installed or upgraded** (including transitive dependencies). No package
operation happens without explicit confirmation. If you decline sudo,
the menu exits gracefully and prints the exact next step:

```sh
sudo ./install-deps.sh               # only if dependencies are needed
./toolkit build -j4
```

Use `./toolkit deps-list` to preview all requested SDKs without modifying
APT. For a machine-readable list of missing packages, run
`bash packaging/install-deps-deb.sh --list-missing`. If `dpkg-dev` is
missing, the setup flow offers to install that small parser prerequisite
first. Noninteractive build commands never trigger the menu or sudo
prompts.

When `.rrpk-build.conf` is absent, rrpk retains its historical all-target
defaults (without GPIO v2), so existing CI jobs and scripts need no menu
input. Explicit `--with-server`, `--with-client`, and `--all` override
the saved **target** selection for that invocation; additional module flags
are retained. To test another profile without modifying the saved plan, set
`RRPK_CONFIG_FILE` to a separate config file.

ESP32 node firmware appears in the target checklist but is **not buildable
yet**: `rustyrig-esp32` currently has no build recipes or toolchain. The
selector refuses to save or run an ESP32-only build instead of returning
an apparently successful empty archive.

Feature resolution lives in `rrpk/packaging/build-config.sh`, which maps
menu selections to each source package's actual Debian `Build-Profiles`.
The existing client and server `config/*.config.json` files remain runtime
or native-build configuration, not an installation checklist; they can move
out of `rustyrig-fw` separately without changing rrpk's manifest.

A minimal package build does not install unrelated add-on source packages,
Hamlib/GPSD/GPIO providers, GTK, or native audio backends when disabled.
Compilation-only SDKs remain in the **build host**, never in runtime
`Depends`; individual `.debs` use `${shlibs:Depends}` and
`${misc:Depends}` to request only their compiled runtime libraries.
Other optional helpers are `Suggests`, not forced `Recommends`.
A client and server share the required core libraries and FWDSP worker;
disabling those requires a separate runtime graph refactor, so this
first menu does not offer an unsafe switch for them.

Check the safety fixtures without any package installation:

```sh
bash tests/test-menuconfig.sh
bash tests/test-package-scope.sh
bash tests/test_audio_backend_scope.sh
```

## FWDSP and SDR bridge selection

`rrbridge` is an ordinary optional source/module selection; disabling it
omits its source package and the SDR transport SDKs it needs. It is not
required for basic chat or rig control.

`FWDSP` is **present in the same shared-module checklist** and its ON/OFF
choice is saved for the v2.0 roadmap. Current client/server builds cannot
run without the FWDSP worker, so an OFF selection produces an actionable
pre-build error and never creates an unusable `.deb`. Re-enable it using
`./toolkit menuconfig` until the v2.0 audio executor no longer depends on it.

The canonical maintainer entry point is `./toolkit`; `./toolkit.sh`
is a compatibility symlink. rrpk's helper implementations moved from
`tools/` to `scripts/`. Upstream source repositories' own `tools/`
directories are unaffected.
