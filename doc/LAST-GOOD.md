# Last-good Debian packages

`build-debs.sh` and `reinstall-debs.sh` maintain exactly **one**
rollback snapshot at `last-good/`, ignored by Git. It contains validated
`.deb` files and `SHA256SUMS`, not an archive of every past version.

- **Before the next build:** if `deb/.rrpk-good.sha256` verifies,
  save that complete previous build in `last-good/`. For old checkouts
  without a manifest, seed the first snapshot only from `.debs` matching
  currently installed versions.
- **Before reinstall cleanup:** snapshot first; clean never touches
  `last-good/`. A partial/failed build never replaces a valid snapshot.
- **After every selected package builds and installs successfully:**
  mark `deb/` as verified and remove stale `.deb` versions. The previous
  snapshot remains available. The next invocation rotates it once.
- **First successful build:** if no previous snapshot exists, establish
  a baseline copy in `last-good/`.

To roll back **manually**, run:

```sh
bash ./restore-last-good.sh
```

The helper verifies checksums, selects only packages currently installed,
simulates an APT transaction, refuses package removals, and asks for
confirmation before downgrading. **A failed build never automatically
reinstalls or downgrades anything.**

A scoped `--with-server` or `--with-client` build keeps only that invocation's
newly generated package files in `deb/`; `last-good/` is the rollback
source for the previously successful package set. Use `--all` for a
synchronized client/server rebuild if installed SDKs are interdependent.

Run the snapshot regression suite with:

```sh
bash tests/test-last-good.sh
```

The packaging repository was originally `master`-based. The `main`
branch was created from the tested `master` head; changing GitHub's
default branch and existing checkouts is a separate maintenance step.
