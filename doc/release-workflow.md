# Coordinated releases

Use `./toolkit -c dev -j8` for each repository's default main/master branch, and `-c experiments` for
experimental branches. The development collection uses default-branch references; test fixtures remain opt-in. rrpk itself stays on master.

## Daily

`./toolkit daily --dry-run` previews the current clean source commits.
`./toolkit daily` creates date/sequence branches such as
`20261208.01-daily` in the checked-out repositories and commits a
collection of exact SHAs to rrpk master. If testdata is absent, its
remote main commit is pinned without creating a branch. Published
collections should never be edited. Use `-c NAME` rather than `-b NAME`
to reproduce the exact snapshot. Detached source checkouts are allowed
for snapshots. They must be clean, including submodules.

## Release

Review and commit changes first. `./toolkit release --patch --dry-run`
checks all source histories and next versions; `--minor` and `--major`
also work. The real command fast-forwards each versioned source main to
the checked-out commit, then invokes the existing coordinated bump script
to commit new versions, push main, and create per-source GitHub releases
and tags. It writes `vX.Y.Z.refs` (named after the coordinated release version)
containing exact release commits. Testdata is pinned, not version-bumped.
If experiments and main diverge, merge main into experiments and test
first. No force-updating main, stashing, or automatic conflict resolution.

Both commands require an up-to-date clean rrpk master, expected first-party
origins and clean selected checkouts. Publication is not atomic across
repositories. If a push or release fails partway through, inspect remote
refs and the local state; do not blindly bump again. `--no-build` skips
the binary workflow request but still publishes source refs.

## Binaries

By default publication dispatches the `Coordinated Debian bundles` workflow
at https://github.com/PripyatAutomations/rrpk/actions/workflows/release-debs.yml
with the collection, release tag and exact rrpk commit. GitHub CLI must
be authenticated. It builds in Debian 13 amd64, with a distinct CI package
revision, installs the built dependency chain in the isolated container,
validates the successful package manifest, and publishes a compressed
tar archive and archive checksum at https://github.com/PripyatAutomations/rrpk/releases.
Dailies are prereleases. No binary release is published for a failed build.
This is initially one distro/architecture, not a promise of universal
Devuan/Debian compatibility. Source releases are published before binary
builds; a failed binary build does not undo source releases.

A dispatch can also be requested manually for a previously published
collection using the exact rrpk manifest commit:

```sh
gh workflow run release-debs.yml --repo PripyatAutomations/rrpk --ref master \
  -f collection=20261208.01-daily -f release_tag=20261208.01-daily \
  -f rrpk_commit=RRPK_COMMIT_SHA
```

Existing release tags/assets are not overwritten. Build failures can be
retried from the same pinned collection before a release exists.

The Debian publisher uses GitHub's workflow token, so its release event
does not automatically start a second workflow. To finish an official
release after the Debian bundle has been published, deliberately dispatch
the all-platform workflow against the same existing immutable tag:

```sh
gh workflow run release-all-platforms.yml --repo PripyatAutomations/rrpk --ref master \
  -f release_tag=vX.Y.Z -f reuse_published_debian=true
```

This verifies the published Debian checksum and exact SOURCE-REFS against
the tagged collection, skips a second Debian build, and builds RPM,
Win64 and macOS. All required jobs must pass before their assets are
attached. Leave the option false only when a Debian build is also needed.
This is a deliberate release action, not an additional nightly trigger.

For local archives, `./toolkit bundle my-build` checks the complete
successful build marker under deb/ and creates dist/rustyrig-*.tar.gz
plus its checksum. It never archives arbitrary stale .debs. The CI bundle
also includes SOURCE-REFS, validated against the pinned collection.
Read INSTALL.txt before installation. CI package revisions are higher
than ordinary local build counters; avoid mixing packages from different
collections or downgrading unintentionally.
