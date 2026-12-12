# CI layout

Normal PRs and packaging edits run lightweight rrpk shell, source-ref,
menuconfig, staging and spec validation checks. They do **not** rebuild full
DEB/RPM/Win64/macOS packages. The RPM linter parses the Fedora spec without
compiling or running rpmbuild.

**Coordinated release:** use GitHub Actions > *Release all platforms
(DEB, RPM, Win64, macOS)* and supply an existing immutable rrpk release tag.
Publishing an rrpk release also starts this workflow. It verifies the pinned
`collections/release-vX.Y.Z.refs` (or daily `.refs`) manifest and runs four
independent build jobs from the same rrpk commit and source SHAs:

- Debian 13 (trixie) amd64 .deb bundle
- Fedora 43 x86_64 split .rpm packages
- Windows UCRT64 native client and NSIS installer (unsigned)
- macOS native client/server and local Homebrew formulas (unsigned)

The previously daily Debian and weekly testing/unstable package builds no longer
run on schedules. The Windows installer job no longer runs automatically when
Windows scripts change. Debian compatibility and shared-runtime integration
remain explicitly dispatchable. The macOS toolkit's Homebrew formula syntax
smoke test and RPM spec parser stay cheap and run on relevant PRs.

For already published releases created by the Debian release workflow, avoid
rebuilding the same Debian assets merely because the GitHub release event fired;
the separate release matrix should verify the attached DEB asset.

Release artifacts are unsigned and must pass platform testing before being
treated as production-ready. Release CI never silently selects moving
component HEADs: all source repositories are checked out from the pinned
collection manifest. Incomplete builds remain visible as independent job
failures; they are not mislabeled as successful release binaries.
