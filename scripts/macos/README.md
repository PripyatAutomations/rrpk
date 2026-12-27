# Portable rrpk on macOS (experimental)

On macOS, `./toolkit` automatically selects **Homebrew**, using the same
`menuconfig`, `deps-list`, `build`, `install`, `reinstall`, and
`uninstall` verbs as Debian. It does **not** copy installed binaries into
`/usr`, `/usr/local`, or `/Applications`. Homebrew owns the installed
client/server keg and uninstallation. The native compiler uses temporary
private `build/macos/prefix` staging; deleting it does **not** uninstall a keg.

Install Xcode command-line tools and Homebrew first; then use:

```sh
./toolkit menuconfig
./toolkit deps-list
./toolkit install-deps        # brew install, no sudo
./toolkit build -j4
./toolkit install
./toolkit reinstall
./toolkit uninstall
```

Native **CoreAudio** is included with RustyAxe, not installed as a separate
driver. GTK3, ncurses and other selected build SDKs come from Homebrew.
Hamlib is supported as an optional *opt-in* dependency (SERVER_HAMLIB=1 in
menuconfig). GPSD, libudev, GPIO/libgpiod and direct RTL-SDR hardware
backends default off on macOS; selecting an unported module must produce
an explicit error instead of silently advertising that feature.
The rrbridge, modem-worker and callsign add-ons have not been ported yet,
so their initial macOS defaults are also off.

`./toolkit build` compiles from normal `rrpk/src` selected checkouts when
present, otherwise from isolated `build/macos/src` clones. It never
resets an existing checkout. The local formula script stages Mach-O
binaries and dylibs in a private tarball, generates two local Ruby formula
files, then `brew install --formula` imports them into Homebrew. No
tap has been published yet.

**Current limitations:** these are experimental local formulas, not
signed or notarized macOS apps. GUI launch, CoreAudio physical I/O and
both fully linked executables require validation; Homebrew packaging is
not proof of runtime functionality. Only the client and server build
targets have been connected to native Darwin compilation so far. Real
radio PTT/TX should remain disconnected during the first Mac smoke tests.

The builder supports `RRPK_MACOS_WORK` for changing its private build
directory and `RRPK_MACOS_SOURCE_DIR` for selecting another set of
read-only checkouts. No `sudo` is used for Homebrew.
