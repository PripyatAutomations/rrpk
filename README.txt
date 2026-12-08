RustyRig Remote Packaging Kit (rrpk)
==================================

Reviewed RustyRig user installation guide:
https://github.com/PripyatAutomations/rustyrig-doc/blob/main/handbook/01-getting-started.md

The rrpk-specific packaging and maintainer instructions below remain in
this repository as source references.

For users: run these commands from the rrpk directory.

  ./install-deps.sh                    Install required build dependencies
  ./reinstall.sh --all                 Build and install all packages
  ./reinstall.sh --with-server -j4     Server plus required dependencies
  ./reinstall.sh --with-client -j4     GTK/TUI client plus dependencies
  ./uninstall.sh --with-client         Remove client applications, keep shared SDKs

The frontends detect your distribution from /etc/os-release. Debian/Devuan
APT package building, reinstalling and uninstalling are supported.
Arch/pacman and Fedora/DNF build-dependency installation is supported;
package reinstall/removal on those platforms is not yet implemented.

For maintainers:

  ./toolkit.sh --help
  ./toolkit.sh build --with-server -j4
  ./toolkit.sh clean-build --all -j4
  ./toolkit.sh cleanup --with-client
  ./toolkit.sh update --all

All build-*, package-manager and packaging-maintenance implementations live
in packaging/, not the repository root. Compilation defaults to -j4; pass
-jN to override. Build individual source projects in dependency order, not
concurrently against a shared checkout.

Working with source branches, tags and collections
-------------------------------------------------

rrpk itself stays on master. The toolkit selects the source repositories
under src/ so that coordinated development branches can be built together.

  ./toolkit.sh -b semantic-actions -j8    Build a development branch
  ./toolkit.sh -t TAG -j8                 Build a common release tag
  ./toolkit.sh -c semantic-actions -j8    Build the shipped collection
  ./toolkit.sh switch --default-refs      Return to normal branches

With -b, repositories that have the requested branch use it; the others
use their remote default branch, with a diagnostic. At least one repository
must have the requested branch. With -t, every selected repository must
have that tag. Use a collection for repositories with different refs.

Creating your own collection (for example, testing):

  ./toolkit.sh collection set testing librustyaxe branch semantic-actions
  ./toolkit.sh collection set testing rustyrig-fw branch semantic-actions
  ./toolkit.sh collection set testing librrprotocol default

Repositories not explicitly listed use their remote default branch.
The first set command creates the collection; further commands edit it.
A collection can mix branch names, tags, full commit IDs and defaults:

  ./toolkit.sh collection set testing REPO tag TAG
  ./toolkit.sh collection set testing REPO commit FULL_SHA
  ./toolkit.sh collection set testing REPO default

Replace REPO, TAG and FULL_SHA with actual repository names and refs.
Branches follow their upstream; tags and commit IDs select detached,
pinned checkouts. Explicit collection refs must exist.

  ./toolkit.sh collection use testing     Switch without building
  ./toolkit.sh -c testing -j8             Switch, build and install
  ./toolkit.sh -c testing --with-client -j8
  ./toolkit.sh collection status          Show actual checked-out refs
  ./toolkit.sh collection list            List available collections
  ./toolkit.sh collection show testing    Show collection definitions
  ./toolkit.sh collection save known-good Save current exact source commits
  ./toolkit.sh collection delete testing Delete the local collection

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

  ./toolkit.sh --default-refs -j8

See doc/source-collections.md for the full reference and safety details.


See packaging/README.md and the doc/ documentation files.

Utility scripts (source fetch/update/test, release management and diagnostics)
are located in tools/. Use ./toolkit.sh help to find them.
