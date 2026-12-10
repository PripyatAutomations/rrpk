# Published build channels

rrpk stays on master. A daily build is a coordinated snapshot of exact
remote default commits of every repository in .modules (including the optional
testdata pin). The GitHub Actions workflow runs at 06:23 UTC every day; run
**Coordinated Debian bundles** manually with all inputs blank for an extra daily.
Changes to the channel/CI scripts on master also trigger this workflow.

The build takes place in a fresh Debian 13 amd64 container. Only after the
full package build, test suite, source revision verification and checksummed
bundle succeed does the publication job push an immutable YYYYMMDD.NN-daily
tag and create a GitHub prerelease with the Debian bundle and SOURCE-REFS.
Failed candidates do not publish a tag. A publication failure after the tag
push may leave a build-passed tag without binary assets; the workflow reports
failure. Existing tags are never overwritten. The candidate commit is attached
to the tag, not pushed to master. UTC dates and two-digit sequence numbers
are used; daily selection rolls back to the newest earlier successful day if
today has none.

    ./toolkit.sh -c daily -j8
    ./toolkit.sh -c release -j8
    ./toolkit.sh -c release-v1.2.3 -j8
    ./toolkit.sh switch -c daily
    ./toolkit.sh collection show release

Release selection lists rrpk vX.Y.Z tags in version order; interactive users
choose a release, noninteractive users get the highest version. Explicit
release-vX.Y.Z and YYYYMMDD.NN-daily names fetch the exact tag's manifest
when not already locally available. Older uncoordinated tags without a
manifest cannot be used as coordinated collections. No fallback to unrelated
source branches or independently selected component versions. Existing dirty
source trees are refused by the shared selector. Package builds use current
rrpk master packaging scripts, with source revisions pinned by the manifest;
the CI tag itself also records the exact rrpk packaging revision used in CI.

Maintainers can still use toolkit daily/release to publish explicitly chosen
source collections and dispatch the same workflow. An rrpk release is not
published by the automatic daily workflow, which only creates prereleases.
