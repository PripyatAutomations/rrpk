# CI layout

Normal PRs and packaging edits run one common smoke job: shell, source-ref,
menuconfig and package-plan regression checks; no source clone or package build. They do **not** rebuild full
DEB/RPM/Win64/macOS packages. A separate optional dispatch can check source staging/cleanup. The Fedora
platform linter parses the Fedora spec without
compiling or running rpmbuild.

**Coordinated release:** use GitHub Actions > *Release all platforms
(DEB, RPM, Win64, macOS)* and supply an existing immutable rrpk release tag.
Publishing an rrpk release also starts this workflow. It verifies the pinned
`collections/release-vX.Y.Z.refs` (or daily `.refs`) manifest and runs four
independent build jobs from the same rrpk commit and source SHAs:

- Debian 13 (trixie) amd64 .deb bundle
- Fedora 45 x86_64 split .rpm packages
- Windows UCRT64 native client and NSIS installer (unsigned)
- macOS native client/server and local Homebrew formulas (unsigned)

Platform smoke checks run only for relevant paths. Debian compatibility
packages are explicitly dispatched, one suite per run (testing by default;
unstable on demand). There are no automatic full package builds on a push.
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

## Daily source selection

`./toolkit -c daily` uses the latest immutable `ci-passed-*` ref written
after a successful Debian bundle, regression gate and artifact upload, and
reads the source SHAs from its pinned manifest. Public GitHub Release assets
are a verified legacy fallback only when there are no CI-passed refs.
Unverified snapshot tags cannot be selected as daily.

## Split repository CI

- `librustyaxe`: one automatic Linux smoke and one consolidated macOS smoke; all former per-feature probes remain manually dispatchable.
- `librustyrig`: fast Linux DSP and combined macOS native checks; complete Debian build must be explicitly dispatched.
- `rustyrig-client`, `rustyrig-rrserver`, `rustyrig-rrbridge`: fast automatic component regressions; full Debian package integration is manual.
- `librrprotocol`: targeted Linux bridge IPC and macOS native checks.

Run full integration before a release or when a PR touches cross-repository
ABIs/auth/media. Automatic smoke checks are **not** a substitute for a
successful full package build or the manual `NEEDS-TESTING` matrix.
