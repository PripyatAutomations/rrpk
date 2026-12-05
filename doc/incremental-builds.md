# Incremental Debian builds

Normal installation and `./reinstall.sh` reuse unchanged, already installed RustyRig
packages instead of cleaning and recompiling all SDKs. `./toolkit.sh build`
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

The cache lives in `deb/.rrpk-build-cache/`; it is local to the checkout
and is not a source-controlled release artifact. A cache miss simply performs
the normal build and verifies the installed package set. Invalid or missing
cached artifacts are never silently treated as successful builds.

Build parallelism (`-jN`) does not invalidate package content. Changing the
client/server build profile can rebuild `rustyrig-fw`, but does not on its
own force an unchanged shared library to rebuild. Relevant changes to a shared
library invalidate downstream packages.

To deliberately rebuild from scratch:

```sh
./toolkit.sh distclean --all
./toolkit.sh build --all
```

`./toolkit.sh cleanup` remains an alias for the same cleaning behavior.
Neither cleanup action touches the separately validated `last-good/` rollback
snapshot.

## Restart after updating rrpk

Before updating source checkouts, `tools/update-all.sh` fast-forwards the
`rrpk` repository itself. If its HEAD changed, it **exits without building
or installing**, explaining that the user must rerun the same command.
This prevents the running installer from using stale, already-sourced shell
definitions after upgrading itself. Source checkouts are updated on the
subsequent invocation. `git pull --ff-only` refuses non-fast-forward merges.
