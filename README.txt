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

    RRPK_JOBS=8 ./build-debs.sh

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
