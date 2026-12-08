# Source collections

rrpk itself stays on master. The toolkit selects references in the source
repositories under src/, not in rrpk.

## Quick start

- `./toolkit.sh -b semantic-actions -j8`: build using the named branch
  wherever it exists. Repositories without the branch use their remote
  default, with an explicit diagnostic. If no selected repo has the
  requested branch, the operation fails.
- `./toolkit.sh -t v1.2.3 -j8`: build a common tag. Tags must exist in
  every selected repository. Different version numbers belong in a collection.
- `./toolkit.sh -c semantic-actions -j8`: build the shipped coordinated
  collection. Its explicit branches must exist.
- `./toolkit.sh switch --default-refs`: switch all selected sources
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
./toolkit.sh collection set lab librustyaxe branch semantic-actions
./toolkit.sh collection set lab rustyrig-fw branch semantic-actions
./toolkit.sh collection set lab librrprotocol tag YOUR_TAG
./toolkit.sh collection use lab
./toolkit.sh -c lab -j8
./toolkit.sh collection save known-good
./toolkit.sh collection show known-good
./toolkit.sh collection status
```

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
