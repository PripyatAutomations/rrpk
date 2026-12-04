# Scoped Debian package builds

All rrpk helper scripts accept the same selectors (no option means `--all`):

| Option | Application packages |
| --- | --- |
| `--all` | Server, client, and their shared dependencies |
| `--with-server` | `rustyrig-server*`, plus shared libraries, common, fwdsp, bridge and applicable modems |
| `--with-client` | `rustyrig-client*`, `gmatrix`, plus shared libraries, common, fwdsp, bridge and applicable modems |

Both `--with-server --with-client` also mean `--all`. Unknown options fail.

```sh
./build-debs.sh --with-client
./reinstall-debs.sh --with-server
sudo ./install-deb-dep.sh --with-client
./cleanup.sh --with-client
./update-all.sh --with-server
./uninstall-debs.sh --with-client
bash tests/test-package-scope.sh
```

## Important safety details

* `build-debs.sh` compiles and installs the selected binary package family; `rustyrig-fw` uses Debian binary-package build profiles to avoid generating the other side. Shared source trees and supporting packages are still built.
* `reinstall-debs.sh` cleans and rebuilds. `build-debs.sh` already installs the new `.deb` files, so reinstall **does not uninstall** the other side or remove shared libraries.
* Scoped `cleanup.sh` preserves `deb/` binaries from the opposite side (though source build objects are shared and must be cleaned before rebuilding).
* `uninstall-debs.sh` removes only explicitly selected application packages. It never uses `apt remove librustyaxe1`: that can remove unrelated products. Shared dependencies can be managed with APT separately.
* `update-all.sh` updates every source directory, because client and server use the same shared source trees.
* Build dependency installation uses a common external prerequisite set for now. The `--with-*` flags choose which source-built application packages to package/install, rather than removing common SDKs.

The build script uses the Debian profile `pkg.rustyrig.server-only` for `--with-server` and `pkg.rustyrig.client-only` for `--with-client`. These profiles are scoped to `rustyrig-fw`; the other source packages still build as dependencies in the order defined by `.modules`.

## Additional source repositories

`rrpk` tracks two optional repositories alongside the core `BUILD`
modules:

* [rustyrig-modems-gpl3](https://github.com/PripyatAutomations/rustyrig-modems-gpl3)
  — independent GPLv3 modem-worker packages. Keep their executables and
  license terms separate from GPLv2 RustyRig core libraries.
* [rustyrig-testdata](https://github.com/PripyatAutomations/rustyrig-testdata)
  — independently licensed sample recordings and synthetic receive fixtures.

`./fetch-all.sh` clones both; `./update-all.sh` pulls them, also cloning
any missing checkout. An empty, newly initialized repository is accepted.

**Debian builds only:** `./build-debs.sh` automatically adds these modules
*after* the core modules when each source checkout contains `Makefile`,
`debian/control` and `debian/changelog`. Until then, `rrpk` fetches them
without attempting a build or package install. Once those files exist, the
optional repository is expected to support the same `make deb` workflow
and emit Debian `.changes` and `.deb` artifacts. No package names,
dependencies, or licensing metadata are invented by `rrpk`.

`build-nopkg.sh` builds and installs the optional repositories after the core,
using their own `all` / `install` targets. `cleanup.sh` invokes their `clean`
targets without assuming they support the core `distclean`; `test-all.sh`
includes their tests. Other platform packaging scripts remain core-only until
the add-ons provide target-specific recipes.

```sh
./fetch-all.sh
./update-all.sh
bash tests/optional-repos.sh
```
