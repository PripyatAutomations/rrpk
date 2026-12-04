
PACKAGING SCRIPT LAYOUT (2026-12)
=================================
Supported top-level entry points:
    ./install-deps.sh    Detect APT/pacman/DNF, install build dependencies
    ./reinstall.sh       Detect distro and run its package reinstall helper
    ./uninstall.sh       Detect distro and run its package removal helper
    ./build-debs.sh      Build and install Debian packages

Implementation scripts now live under packaging/; old build-*, dependency,
cleanup and Debian names remain wrappers. All scripts run relative to rrpk's
root, so src/ and deb/ paths are unchanged.

Debian reinstall/uninstall and dependency installation are implemented.
Arch/RPM dependency installation is implemented via the source profile;
reinstall/uninstall for Arch/RPM are NOT YET IMPLEMENTED and error explicitly.
Unsupported Windows and QEMU build placeholders likewise report an error.

Build concurrency defaults to -j4, with -jN, -j N, or --jobs=N overrides.
Debian also accepts DEB_BUILD_OPTIONS=parallel=N. Compilation is parallel;
package installation remains ordered to preserve versioned SDK dependencies.
Example:
    ./reinstall.sh --with-server -j4
    ./reinstall.sh --with-client --jobs=8
    ./install-deps.sh --with-server --headless-audio

Read packaging/README.md for details. Verify lightweight dispatch logic with:
    bash tests/test-package-manager-dispatch.sh

Rusty Rig Remote Packaging Kit (R3PK)
-------------------------------------
You'll need to drop ISOs for the desired targets in iso/ if you want to use
cross-building.

For now only fedora and win64 use VM building.

It should automatically pull needed sources and build/install packages


This folder contains everything but the needed iso's to automate building packages
for RustyRig remote for the following targets:
	* Debian
	* Fedora
	* Win64
	* ArchLinux

Right now the scripts do the following:
	build-debs.sh		Build deb packages (and install them!)
	build-nopkg.sh		Build and install without a package manager
	cleanup.sh		Cleanup the tree
	fetch-all.sh		Fetch all source modules
	uninstall-nopkg.sh	Uninstall unpackaged builds
	update-all.sh		Update all sources
	countlines.sh		Count source lines by module and language (Perl + Git)


USAGE
=====
 When first cloned, do ./fetch-all.sh to grab the sources.


After that, you will probably want to use build-deb.sh or similar script for
your distro. It will update tree then build packages and install them as they
are built, since the libraries must be installed to build the rest of this mess.

*** sudo will be used by default to accomplish installation -- sorry! ***

./update-all.sh will pull latest without building it


FRESH REINSTALL
===============
Do something like this:
	./cleanup.sh; sudo ./uninstall-$DISTRO.sh; ./build-$DISTRO.sh

	or use ./reinstall-debs.sh or the like if it exists!

PARALLEL DEBIAN BUILDS
======================
./build-debs.sh builds source packages in dependency order and uses all
available logical CPUs within each package. To limit compile parallelism:

    ./build-debs.sh -j8

If DEB_BUILD_OPTIONS already contains parallel=N, that value wins. This is
standard Debian debhelper parallelism, not simultaneous installation of
packages that depend on each other.

SSTV DECODER PACKAGING
======================
SSTV is enabled by default in rustyrig-fw modem builds and the generated
rustyrig-modems Debian package. The build obtains the optional decoder's
source into rustyrig-fw/ext/sstv-ref if it isn't already present; existing
checkouts are preserved. To omit this worker:

    WITH_SSTV=no ./build-debs.sh

The external sstv-ref source has no declared redistribution license. Verify
permission before redistributing packages containing the compiled worker.

OPTIONAL AUDIO BACKENDS
=======================
PulseAudio/PipeWire-Pulse and native ALSA support are separately packaged as
librustyaxe-pulse and librustyaxe-alsa. Neither is a required dependency of
librustyaxe1, rrclient or rrserver. Select a backend at initial install:

    ./install-deb-dep.sh --with-server --headless-audio --audio-backends=pulse
    ./build-debs.sh --with-server --headless-audio --audio-backends=pulse

Later add ALSA without losing the already-installed Pulse module:

    ./install-deb-dep.sh --with-server --headless-audio --audio-backends=alsa
    ./build-debs.sh --with-server --headless-audio --audio-backends=alsa

Accepted backend choices: keep (default), pulse, alsa, both, none.
"keep" retains and updates just the backends already installed.
Explicit pulse/alsa choices ADD the requested backend, while retaining
and upgrading other installed backends. "none" does not add a new backend
and does not remove installed ones. To uninstall one, use apt remove.

A backend .deb can also be installed later using apt when its version
matches the installed librustyaxe1. Restart rrclient/rrserver to detect
the newly installed module. In client/server configuration:

    [modules]
    librustyaxe-pulse=noload

disables that backend independently without uninstalling it. The
modules currently provide shared device discovery; full PCM stream and
card-profile operations still need migration to the module ABI. The
headless-server build avoids direct Pulse/ALSA SDKs. A normal rrclient
build currently retains its direct libpulse dependency.
