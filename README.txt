RustyRig Remote Packaging Kit (rrpk)
==================================

Reviewed RustyRig user installation guide:
https://github.com/PripyatAutomations/rustyrig-doc/blob/main/handbook/01-getting-started.md

The rrpk-specific packaging and maintainer instructions below remain in
this repository as source references.

For users: run these commands from the rrpk directory.
The first interactive build offers a feature menu; reopen it at any time with:

  ./toolkit menuconfig                   Choose client/server and optional plugins
  ./toolkit config-show                  Show saved selection
  ./toolkit deps-list                    Preview build-only dependencies


  ./toolkit install-deps                    Install required build dependencies
  ./toolkit plan                        Review selected build targets and profiles
  ./toolkit reinstall                   Build and install selected components
  ./toolkit reinstall -j4               Same, with up to four compiler jobs
  ./toolkit uninstall                   Remove components selected in menuconfig

Component selection is saved by menuconfig. Omit --with-server, --with-client,
and --all; these legacy flags are reserved for CI compatibility.

The frontends detect your distribution from /etc/os-release. Debian/Devuan
APT package building, reinstalling and uninstalling are supported.
Arch/pacman and Fedora/DNF build-dependency installation is supported;
package reinstall/removal on those platforms is not yet implemented.

For maintainers:

  ./toolkit --help
  ./toolkit build -j4
  ./toolkit clean-build -j4
  ./toolkit cleanup
  ./toolkit update

All build-*, package-manager and packaging-maintenance implementations live
in packaging/, not the repository root. Compilation defaults to -j4; pass
-jN to override. Build individual source projects in dependency order, not
concurrently against a shared checkout.

Independent worker source packages
----------------------------------

rrpk now checks out and packages rustyrig-rrbridge and rustyrig-modems
separately, after librustyrig installs rustyrig-dev. Native application
changes no longer implicitly compile receiver transports or modem workers. Each worker
repository has its own .gitignore, Makefile, Debian control and changelog.

Worker package build-cache keys depend on their source revision, shared
library dependencies and the installed worker-facing SDK headers. Changes
to unrelated native application implementation files do not force recompilation.
A public SDK header change invalidates the corresponding worker cache.

SSTV's optional reference implementation is not licensed for redistribution.
It is excluded from the Debian package by default. For a locally reviewed
build only, set WITH_SSTV=yes when running a packaging command.

Working with source branches, tags and collections
-------------------------------------------------

rrpk itself stays on master. The toolkit selects the source repositories
under src/ so that coordinated development branches can be built together.

  ./toolkit -c dev -j8                 Rolling development (main)
  ./toolkit -c experiments -j8         Experimental branches
  ./toolkit -t TAG -j8                 Build a common release tag
  ./toolkit -c semantic-actions -j8    Build the shipped collection
  ./toolkit switch --default-refs      Return to normal branches

With -b, repositories that have the requested branch use it; the others
use their remote default branch, with a diagnostic. At least one repository
must have the requested branch. With -t, every selected repository must
have that tag. Use a collection for repositories with different refs.

Creating your own collection (for example, testing):

  ./toolkit collection set testing librustyaxe branch semantic-actions
  ./toolkit collection set testing rustyrig-client branch semantic-actions
  ./toolkit collection set testing librrprotocol default

Repositories not explicitly listed use their remote default branch.
The first set command creates the collection; further commands edit it.
A collection can mix branch names, tags, full commit IDs and defaults:

  ./toolkit collection set testing REPO tag TAG
  ./toolkit collection set testing REPO commit FULL_SHA
  ./toolkit collection set testing REPO default

Replace REPO, TAG and FULL_SHA with actual repository names and refs.
Branches follow their upstream; tags and commit IDs select detached,
pinned checkouts. Explicit collection refs must exist.

  ./toolkit collection use testing     Switch without building
  ./toolkit -c testing -j8             Switch, build and install
  ./toolkit -c testing -j8
  ./toolkit collection status          Show actual checked-out refs
  ./toolkit collection list            List available collections
  ./toolkit collection show testing    Show collection definitions
  ./toolkit collection save known-good Save current exact source commits
  ./toolkit collection delete testing Delete the local collection

Collections are stored in .rrpk-collections/ (local, ignored by Git) or
collections/ (shared, tracked presets). Each .refs file contains lines of
the form "repository branch|tag|commit|default value"; default uses "-".
Local collections override shared collections with the same name.
The save command captures current commits rather than moving branches,
and refuses to overwrite an existing collection.

A normal build/update without a ref option follows the current source
checkouts; detached commits remain pinned. Use -c again to reapply a
collection. The --with-testdata option still controls fixture checkout.

Switches refuse dirty worktrees and divergent target branches, rather
than automatically stashing or resetting changes. Use collection status
to inspect the result. Changed refs invalidate build state so that
same-version development branches cannot reuse incompatible SDK objects.
A switch is not atomic across repositories if a checkout or submodule
operation fails; fix the error and rerun it.

Returning to the normal build:

  ./toolkit --default-refs -j8

Daily snapshots, releases and downloadable Debian packages
---------------------------------------------------------

The shipped dev collection follows main; experiments follows the
experimental branch in each source repository. rrpk remains on master.

  ./toolkit -c dev -j8
  ./toolkit -c experiments -j8
  ./toolkit daily --dry-run
  ./toolkit daily
  ./toolkit -c 20261208.01-daily -j8   Example dated snapshot
  ./toolkit release --patch --dry-run
  ./toolkit release --patch
  ./toolkit bundle my-local-build


or

./toolkit daily
./toolkit release --patch

Daily publishes clean current source commits under a date/sequence
branch and writes a shipped collection with exact commit IDs. Release
requires clean source checkouts whose commits include remote main;
it fast-forwards main, runs the existing version bump and source
release workflow, and saves release-vX.Y.Z with the exact new commits.
Commit work separately before publishing. Resolve divergence locally;
no automatic conflict resolution or overwrites of existing daily refs.
Use --minor or --major as appropriate. Both publishing commands default
to requesting the GitHub Actions Debian bundle build; --no-build
publishes source only. Authenticate git and gh first. Cross-repository
publication cannot be atomic; if interrupted, inspect the refs already
published before retrying.

Successful CI builds appear at:
https://github.com/PripyatAutomations/rrpk/releases
The first supported binary target is Debian 13 (trixie) amd64.
Each archive contains all selected .debs, SHA256SUMS, INSTALL.txt and
the pinned source manifest. Dailies are prereleases. A failed package
build does not publish a binary release. Local toolkit bundle requires
a successful checksum-verified deb/ build and writes into dist/.

See doc/source-collections.md and doc/release-workflow.md for details.


See packaging/README.md and the doc/ documentation files.

Utility scripts (source fetch/update/test, release management and diagnostics)
are located in scripts/. Use ./toolkit help to find them.
The old ./toolkit.sh command remains a symlink for existing scripts.
