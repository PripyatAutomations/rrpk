# Incremental Debian builds

Normal installation and `./reinstall.sh` reuse unchanged, already installed RustyRig
packages instead of cleaning and recompiling all SDKs. `./toolkit build`
uses the same behavior.

The build proceeds in dependency order (librustyaxe, librrprotocol,
callsign-lookup, rustyrig-fw, plus packaged optional modules).
A package can be reused only when:

- Its source Git revision and tracked changes, relevant build profiles and
  flags, toolchain version, and preceding dependency build keys match.
- The previously produced `.deb` files are still present and pass SHA-256 checks.
- Each package selected for installation already has that **exact** version
  fully installed according to dpkg.
- No untracked source/build-input files are present that would invalidate the
  tracked Git comparison.

The cache lives in `deb/.rrpk-build-cache/`; each source keeps a private copy of
its latest verified binaries so a targeted build cannot evict unrelated packages.
The public `deb/` directory still contains only the current successful selection.
It is local to the checkout
and is not a source-controlled release artifact. A cache miss simply performs
the normal build and verifies the installed package set. Invalid or missing
cached artifacts are never silently treated as successful builds.

Build parallelism (`-jN`) does not invalidate package content. Changing the
client/server build profile can rebuild `rustyrig-fw`, but does not on its
own force an unchanged shared library to rebuild. Relevant changes to a shared
library invalidate downstream packages. The fingerprint includes an explicitly versioned common compiler/packaging
contract plus module-specific build options, not the full source of the
package-build driver. Client-only argument changes cannot invalidate
`librustyaxe` and other shared SDK packages. Each cache miss reports why: changed key components, untracked source
input, missing/corrupt artifact, or mismatched installed package. An older cache schema upgrade from v3 to v4 rebuilds the selected sources.
An existing v4 SDK cache with the legacy whole-function recipe fingerprint
is migrated without rebuilding, but only when all other build inputs match,
its package artifacts pass checksum and dpkg-installed-version verification,
and any transitive dependencies were also verified cache hits. Real source,
toolchain, build options or ABI changes still invalidate the cache.

## Debian package builds preserve existing compiler objects

An ordinary rrpk-managed build passes `RRPK_INCREMENTAL_PACKAGE=1` to
the selected source recipe. Its `dpkg-buildpackage` invocation uses `-nc`
to skip Debian's **unconditional pre-build clean**, since
`rrpk_rebuild_prepare` already cleans when a version, headers, build recipe,
history rewrite, or explicit pending rebuild actually requires it.

Without `-nc`, `debian/rules clean` invokes `distclean` (in particular
for rrclient) before *every* package, defeating the source-revision/object
incremental logic. rrpk now runs `dh_clean` just before the Debian build:
it removes stale `debian/files`, generated substvars and package staging
metadata **without removing compiler objects**. This is required because
`dpkg-genchanges` otherwise can reference a deleted `+rN.buildinfo` from
an earlier local revision and fail after successfully compiling packages. The package's normal debhelper build and install phases
still run and its Debian staging directories are cleared by package-specific
helpers; this switch does not skip compilation or package verification.

Direct `make deb` outside rrpk retains Debian's standard clean-before-build
behavior. An intentional `./toolkit reinstall`, `distclean` or
`clean-build` remains a full rebuild. The first build after this particular
source recipe change may clean once, because the recipe itself changed;
subsequent ordinary source-only commits should preserve other objects.

For GTK-only changes, try:

```sh
./toolkit -c v1.2.1-pre build --package rustyrig-client -j8
```

This still checks and reuses client prerequisites but avoids selecting the
unrelated server and modem builds. Watch for `[INCR]` in place of
`[CLEAN]`, and for a much smaller list of compiler invocations.

## Source commits versus full cleans

For a source commit that changes only ordinary implementation files, rrpk
now keeps existing compiler objects and lets the repository's incremental
Makefile rebuild changed translation units. Git-changed files are touched
before compiling so stale checkout timestamps cannot hide a modification.

A changed version, explicit pending rebuild, missing/non-ancestor previous
commit, deleted source, changed public header or changed build recipe still
forces `clean`/`distclean` for safety. The console distinguishes
`[INCR]` from `[CLEAN]`. A Debian package cache miss still produces a
new package revision; saving compilation time is separate from skipping an
APT install. `./toolkit reinstall` remains a deliberate full rebuild.

During `./toolkit build`, `[CACHED]` source packages are skipped entirely.
If all ten sources show `[INSTALL]`, inspect the preceding `[MISS]`
messages: a collection build may legitimately repackage all ten when their
revisions, profiles or dependent SDK ABIs changed. A targeted
`--package` build avoids selecting unrelated sources.

## Fast patchbay module iteration

Loadable patchbay modules can change without rebuilding their host executables.
The incremental cache hashes patchbay **public SDK headers and Debian interface
metadata** separately from module implementations. Changing only
`blocks/timers/module.c` (or another module implementation) rebuilds the
patchbay source but **does not** invalidate unchanged `librustyrig`,
`rustyrig-client` or `rustyrig-rrserver` packages. Changes to an exported
header/ABI or packaging contract still invalidate consumers; clients also
rebuild when their **own source revisions change**.

For the quickest edit/test cycle, build just the affected binary package:

```sh
./toolkit -c v1.2.1-pre build --package librustyrig-patchbay-timers -j8
# or replace timers with logic, dsp, filters, detectors, switches, etc.
```

`./toolkit -c v1.2.1-pre modules -j8` installs *all* patchbay module
packages, without requesting client/server reverse dependencies.
`./toolkit -c v1.2.1-pre build -j8` checks every selected source against
the cache and builds only invalidated packages. The public-interface cache
key is new, so the first full build after upgrading rrpk may refresh older
downstream cache records once; use the targeted package form for immediate
module-only rebuilds. Neither command runs CI.

To deliberately rebuild from scratch:

```sh
./toolkit distclean --all
./toolkit build --all
```

`./toolkit cleanup` remains an alias for the same cleaning behavior.
Neither cleanup action touches the separately validated `last-good/` rollback
snapshot.

## Restart after updating rrpk

Before updating source checkouts, `scripts/update-all.sh` fast-forwards
`rrpk/master`. Changes **only** under `.github/workflows/` are CI
orchestration and do not affect the local build: the update proceeds
normally, without a restart or cache invalidation.

If any other tracked rrpk file changed, the update **exits without building
or installing**, explaining that the user must rerun the same command.
This prevents the running installer from mixing stale, already-sourced shell
definitions with upgraded toolkit/build scripts. Source checkouts are updated
on the subsequent invocation. `git pull --ff-only` still refuses
non-fast-forward merges. Debian package cache keys are based on the
relevant build inputs and source revisions, not the rrpk Git HEAD.
