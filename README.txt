RustyRig Remote Packaging Kit (rrpk)
==================================

rrpk builds and installs RustyRig from its coordinated source repositories.

Quick start
-----------

1. Install Git, Bash and sudo (on Linux), then clone rrpk:

   git clone https://github.com/PripyatAutomations/rrpk.git
   cd rrpk

2. Start the guided installation:

   ./toolkit install

Keep rrpk itself on master. For prerelease builds, select v1.2.1-pre as
the source collection in menuconfig, not as rrpk's own branch. If you
switched the toolkit checkout, run git switch master before setup.

That's it. The wizard lets you choose the client/server and optional features,
select the source collection, fetch source repositories, preview and approve
build dependencies, and approve the build and installation. A new server asks
for station identity and service configuration before it can start. No
automatic dependency or package removal is performed without consent.

Run the same command to resume if setup stops. The first run requires an
interactive terminal. Never run the entire toolkit with sudo; the toolkit
requests privilege only when the package manager needs it.

Frequently used commands
------------------------

   ./toolkit install            Guided setup, build and installation
   ./toolkit menuconfig         Change selected components and sources
   ./toolkit config-show        Show your saved choices
   ./toolkit plan               Preview the build plan
   ./toolkit deps-list          Preview build dependencies
   ./toolkit build              Build/install with saved settings
   ./toolkit build -j4          Override compiler job count
   ./toolkit update             Update current source checkouts
   ./toolkit collection status  See currently selected source revisions
   ./toolkit --help             Advanced commands and options

For testers: select the v1.2.1-pre source collection in menuconfig, or use
./toolkit -c v1.2.1-pre -j4 after initial configuration. The development
collection follows current source branches; pinned release collections
remain reproducible.

Supported installers: Debian/Devuan (DEB), Fedora/RPM and macOS/Homebrew.
Other platforms and optional features may have experimental package support.

User handbook:
https://github.com/PripyatAutomations/rustyrig-doc/blob/main/handbook/01-getting-started.md

Maintainer notes: packaging/README.md and doc/.
