# Published build channels

rrpk stays on master. A daily build is a coordinated snapshot of exact
remote default commits of every repository in .modules (including the optional
testdata pin). There is no scheduled package build: maintainers can run
**Coordinated Debian bundles** manually with all inputs blank to build and
publish a daily candidate without making every push expensive.

The build takes place in a fresh Debian 13 amd64 container. Only after the
full package build, test suite, source revision verification and checksummed
bundle succeed does the publication job push an immutable YYYYMMDD.NN-daily
tag and create a GitHub prerelease with the Debian bundle and SOURCE-REFS.
Failed candidates do not publish a tag. A publication failure after the tag
push may leave a build-passed tag without binary assets; the workflow reports
failure. Existing tags are never overwritten. The candidate commit is attached
to the tag, not pushed to master. UTC dates and two-digit sequence numbers
are used; daily selection rolls back to the newest earlier CI-passed package build
(or verified published release) if today has none.

    ./toolkit -c daily -j8
    ./toolkit -c release -j8
    ./toolkit -c v1.2.3 -j8
    ./toolkit switch -c daily
    ./toolkit collection show release

Release selection lists rrpk vX.Y.Z tags in version order; interactive users
choose a release, noninteractive users get the highest version. Explicit
vX.Y.Z and YYYYMMDD.NN-daily names fetch the exact tag's manifest
when not already locally available. Historical release-vX.Y.Z manifests remain
readable without changing their immutable tags. Older uncoordinated tags without a
manifest cannot be used as coordinated collections. No fallback to unrelated
source branches or independently selected component versions. Existing dirty
source trees are refused by the shared selector. Package builds use current
rrpk master packaging scripts, with source revisions pinned by the manifest;
the CI tag itself also records the exact rrpk packaging revision used in CI.

Maintainers can still use toolkit daily/release to publish explicitly chosen
source collections and dispatch the same workflow. An rrpk release is not
published by the automatic daily workflow, which only creates prereleases.

For `./toolkit -c daily`, a package build must have passed fully. After a
successful Debian bundle, tests, and artifact uploads, CI records an immutable
`ci-passed-YYYYMMDD.NN-daily` tag on its exact rrpk snapshot commit. This does
not create a public GitHub Release and never advances rrpk/master. The toolkit
reads this tag and its pinned source manifest. For older builds without this
marker, published release assets (archive, checksum, SOURCE-REFS) are an
accepted fallback; that fallback requires curl and python3. Failed or
unfinished builds cannot replace the last good daily.
