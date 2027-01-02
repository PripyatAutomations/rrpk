# Source collections

rrpk itself stays on master. The toolkit selects references in the source
repositories under src/, not in rrpk.

`rustyrig-fw` is retired and must never appear in a source collection or
be built, linked, fetched or edited. If an old checkout remains under
`src/rustyrig-fw`, source selection and builds move it to an ignored,
unique `.rrpk-retired/rustyrig-fw.*/rustyrig-fw` directory, preserving all
local changes and Git history. Linked Git worktrees require manual relocation
before continuing. No source files are deleted by this migration.

## Quick start

- `./toolkit -c dev -j8`: follow each source repository's moving default
  branch (main/master); no staging branches or release pins are used.
- `./toolkit -c v1.2.0 -j8`: select the exact, immutable v1.2.0 source
  snapshot (historical `release-v1.2.0` manifests still resolve).

- `./toolkit -b semantic-actions -j8`: build using the named branch
  wherever it exists. Repositories without the branch use their remote
  default, with an explicit diagnostic. If no selected repo has the
  requested branch, the operation fails.
- `./toolkit -t v1.2.3 -j8`: build a common tag. Tags must exist in
  every selected repository. Different version numbers belong in a collection.
- `./toolkit -c semantic-actions -j8`: build the shipped coordinated
  collection. Its explicit branches must exist.
- `./toolkit switch --default-refs`: switch all selected sources
  to their remote default branches without building.

The same reference options work with build, clean-build, source-build,
fetch, update and reinstall.sh. Scope flags and compiler job counts retain
their normal meaning. Switching changes the actual local checkouts; ordinary
subsequent update/build follows checked-out branches and leaves detached
commits (including tags) pinned. No separate active-collection file is needed.

## Named collections

Shipped collections are plain text files in collections/; local collections
are in the ignored .rrpk-collections/ directory. Each non-comment line is
`repository branch|tag|commit|default value`. Use '-' as the value for
default. Commit entries use full SHA-1 IDs. Unlisted repositories use their
remote default; testdata still requires --with-testdata.

For example:

```sh
./toolkit collection set lab librustyaxe branch semantic-actions
./toolkit collection set lab rustyrig-client branch semantic-actions
./toolkit collection set lab librrprotocol tag YOUR_TAG
./toolkit collection use lab
./toolkit -c lab -j8
./toolkit collection save known-good
./toolkit collection show known-good
./toolkit collection status
```

The built-in `dev` alias is authoritative: older local `dev.refs` files
cannot silently override it with stale pins. Release and prerelease
collections use `vX.Y.Z` or `vX.Y.Z-rcN` names and exact source commits.

Set creates or edits a local collection. If a shipped collection exists
with the same name, set copies it into a local override. Delete removes
the local override, revealing the shipped version again. Save refuses to
overwrite an existing name and pins the actual commits in all cloned
repositories; absent/empty optional repositories use their defaults.
A pinned commit must still be available locally or fetchable from origin.

## Safety and rebuilding

Explicit selection preflights all existing worktrees and resolves all refs
before switching. It refuses uncommitted tracked/untracked changes and
local target branches that cannot be fast-forwarded to the remote commit.
It does not stash, reset or force-push. A network error is not a missing
branch. New clones, remote-tracking refs and fetched tags may already be
created during preflight. A later checkout/submodule failure can leave a
partially switched collection; rerun selection after resolving the error,
and use collection status to inspect it. Do not run concurrent builds or
switches in the same rrpk checkout.

Selected branches gain upstream tracking even in old single-branch shallow
clones. Tags and commit pins use detached HEAD. Pinned submodules are
initialized/updated. A changed selection invalidates source build stamps
for all selected repositories, and the Debian cache honors pending rebuild
markers. This prevents same-version branches from reusing objects or SDK
packages compiled against a different ABI.

Selecting an older tag does not override APT's package downgrade policy.
The normal package safety checks and last-good snapshot remain in effect.

If rrpk updates itself during a build/update, its existing exit-75 restart
rule still applies; rerun the command with the same options.

## Regression tests

`bash tests/test-source-refs.sh` uses local temporary Git repos only;
it does not build or install RustyRig. CI runs these tests on master.
