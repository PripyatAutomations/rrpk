# Scoped Debian package builds

All rrpk helper scripts accept the same selectors (no option means `--all`):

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
./toolkit.sh update --with-server
./uninstall.sh --with-client
bash tests/test-package-scope.sh
```

## Important safety details

* `packaging/build-debs.sh` compiles and installs the selected binary package family; `rustyrig-fw` uses Debian binary-package build profiles to avoid generating the other side. Shared source trees and supporting packages are still built.
* `reinstall.sh` cleans and rebuilds. `packaging/build-debs.sh` already installs the new `.deb` files, so reinstall **does not uninstall** the other side or remove shared libraries.
* Scoped `packaging/cleanup.sh` preserves `deb/` binaries from the opposite side (though source build objects are shared and must be cleaned before rebuilding).
* `uninstall.sh` removes only explicitly selected application packages. It never uses `apt remove librustyaxe1`: that can remove unrelated products. Shared dependencies can be managed with APT separately.
* `tools/update-all.sh` updates every source directory, because client and server use the same shared source trees.
* Build dependency installation uses a common external prerequisite set for now. The `--with-*` flags choose which source-built application packages to package/install, rather than removing common SDKs.

The build script uses the Debian profile `pkg.rustyrig.server-only` for `--with-server` and `pkg.rustyrig.client-only` for `--with-client`. These profiles are scoped to `rustyrig-fw`; the other source packages still build as dependencies in the order defined by `.modules`.

## Additional source repositories

The optional **production** source is
[rustyrig-modems-gpl3](https://github.com/PripyatAutomations/rustyrig-modems-gpl3).
`./toolkit.sh fetch`, `./toolkit.sh update` and `./packaging/build-debs.sh` fetch,
build and install its separately licensed workers by default because users
can select those modems without ever installing test recordings.

**The large test-only repository is NOT a production prerequisite.**
[rustyrig-testdata](https://github.com/PripyatAutomations/rustyrig-testdata)
is deliberately excluded from normal source downloads, builds and package
installs. To opt into the recording fixtures, add `--with-testdata`:

```sh
./toolkit.sh fetch --with-testdata
./toolkit.sh update --with-testdata
./packaging/build-debs.sh --all --with-testdata
./reinstall.sh --with-client --with-testdata
./packaging/build-nopkg.sh --with-testdata
./toolkit.sh test --with-testdata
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
./toolkit.sh fetch
./toolkit.sh update
bash tests/optional-repos.sh
```
