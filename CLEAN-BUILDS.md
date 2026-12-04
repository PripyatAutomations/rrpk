# Clean Debian sid builds

This is a separate verification path from `packaging/build-debs.sh`. It must not
install generated RustyRig binaries onto the development host.

## Host setup (Devuan/Debian)

```sh
sudo apt-get install pbuilder debootstrap devscripts dpkg-dev lintian git gzip
bash packaging/setup-clean-chroot.sh
./toolkit.sh update --all
git -C src/rustyrig-fw submodule update --init ext/ft8_lib
bash packaging/build-clean-debs.sh --all -j4
```

Use `--with-server`, `--with-client`, `--with-testdata`, or `-jN`
in place of `--all -j4`. The standard rrserver/rrclient JSON build
profiles remain in `src/rustyrig-fw/config/`; client-only/server-only
selection also sets the Debian build profile for the dependency solver.

```sh
RRPK_CLEAN_OUTPUT=/tmp/rrpk-sid bash packaging/build-clean-debs.sh --all
RRPK_PBUILDER_BASE=/somewhere/sid-base.tgz bash packaging/build-clean-debs.sh --all
RRPK_DEBIAN_MIRROR=https://deb.debian.org/debian bash packaging/setup-clean-chroot.sh
```

Each source is snapshot from its **committed** HEAD. Commit source changes
before building. A source tarball is created for each source package, then
pbuilder starts with the same pristine sid chroot. The indexed local APT
repository makes preceding SDK packages available as *dependencies* without
installing them in the host or in the pristine base image.

The FT8 MIT-licensed git submodule is included in the temporary source
snapshot to prevent a network checkout during the chroot build. The external
SSTV reference code is **not** bundled into distributable source packages
without redistribution rights; the default Debian build disables it.

Output: `clean-build/results/` (packages), `clean-build/repository/`
(internal APT repo), and `clean-build/logs/` (individual source, build,
and Lintian reports). Lintian runs `-EviIL +pedantic --fail-on error,warning`.
Review all warnings/info/pedantic reports and fix issues where feasible;
do not suppress tags without explaining a genuine exception.

Requirements and limits: use a Debian-compatible host with root/sudo
access to create chroots; the environment must be able to reach Debian sid
mirrors. Builds have not been proven reproducible until the same source is
built twice and output differences are compared. This workflow does not
claim that binary installation tests or all modem integration tests pass.
