# RustyRig Packaging Kit (rrpk)

Build and install RustyRig without memorizing packaging commands.

Project-wide historical backlog and current integration status: **[PROGRESS.md](PROGRESS.md)**. Detailed subsystem checklists remain with the individual source repositories.

## Quick start

Clone the toolkit (requires **Git**, **Bash**, and an interactive terminal). **whiptail/libnewt is optional**: without it, setup and `./toolkit menuconfig` use the plain-text configuration prompts. Install your distribution's `whiptail`/`libnewt` package if you prefer the full-screen menu.

```sh
git clone https://github.com/PripyatAutomations/rrpk.git
cd rrpk
./toolkit install
```

Keep the **rrpk toolkit itself on master**. To build the prerelease, select
`v1.2.1-pre` as the **source collection** in menuconfig; do not switch
the rrpk checkout to that branch. If you already did, run
`git switch master` before restarting setup.

The installer guides you through **component selection → source checkout → dependency review → build and installation**. You choose the source collection, client/server features, and optional plug-ins. Dependencies and the final build/install require your approval. The package manager requests elevated privileges only when necessary.

A new server is configured through its debconf identity and service prompts before activation. If you stop partway through, run `./toolkit install` again.

### Native LV2 versus GStreamer

`./toolkit menuconfig` → **Shared / add-on modules** contains **Native
LV2 DSP**, enabled by default and independent of the existing **FWDSP**
GStreamer worker. The same setting is available in `./toolkit config`.
Disabling it builds and installs no new `rrlv2dsp` worker, does not pull
`liblilv-dev` or `lv2-dev` into a Debian build, and does **not**
remove an already installed native LV2 package or its dependencies.
GStreamer stays enabled. Native LV2 uses its own optional Debian/RPM
package `rustyrig-lv2dsp`; saved graph pages and INSIDE wiring remain
visible even if that worker is unavailable. Restart the build after
changing the option, so its package cache signature changes.

**Do not use `sudo ./toolkit install`.** Run as your normal user; the toolkit handles privileged package operations separately.

## Useful commands

| Command | Purpose |
| --- | --- |
| `./toolkit install` | Guided setup or resume |
| `./toolkit menuconfig` | Full-screen config menu when whiptail is installed; otherwise plain-text prompts |
| `./toolkit config` | Plain-text question-and-answer config; no whiptail needed |
| `./toolkit config-show` | Show saved choices |
| `./toolkit plan` | Preview the selected build |
| `./toolkit deps-list` | Preview build dependencies |
| `./toolkit build` | Build/install the saved selection |
| `./toolkit build -j4` | Override compiler jobs |
| `./toolkit update` | Update selected checkouts |
| `./toolkit collection set v1.2.1-pre` | Select and persist the active source collection (same as menuconfig) |
| `./toolkit collection set NAME REPO branch\|tag\|commit REF` | Edit a repository ref inside a collection without selecting it |
| `./toolkit collection status` | Show source revisions |
| `./toolkit --help` | All advanced commands |

## Source-reference implementation

Source selection has three small Bash modules, loaded through the
backward-compatible `scripts/source-refs.sh` entry point:

- `source-collection-defs.sh` validates collection names, ref kinds and
  manifest records without changing checkouts.
- `source-git-safety.sh` handles cloning, generated-file exclusions,
  dirty-tree preflight, remote-default discovery and branch tracking.
- `source-sync.sh` resolves targets, verifies every requested ref,
  preflights all trees, invalidates build stamps before switching and
  applies fast-forward-only checkouts.

The integration harness `tests/test-source-refs.sh` and the module
boundary test `tests/test-source-ref-modules.py` protect this contract.
They do not need a live network for their tests.

## How source updates work

`./toolkit menuconfig` updates **rrpk/master only**, then shows the
configuration menu. If whiptail is unavailable or the terminal is too small,
it uses the plain-text prompts instead. To use the full-screen menu, install
whiptail/libnewt with your system package manager and rerun the command. `./toolkit config` always uses prompts
and retains each existing value when you press Enter. Neither form installs
packages merely by selecting a feature. Source repositories are not fetched
or switched until you confirm the configuration; cancelling leaves source
checkouts alone. The prompt wizard uses the same validated configuration file
as menuconfig, and works when stdout is redirected but a controlling TTY exists.

`./toolkit collection use v1.2.1-pre` (or the one-argument
`collection set v1.2.1-pre`) switches checkouts and saves that collection
in `.rrpk-build.conf`. Later `./toolkit build` and `./toolkit update`
use that same saved choice unless you override it with `-c`.

`./toolkit update` first fast-forwards rrpk/master, then synchronizes
selected source checkouts using their declared collection refs. If rrpk's
executable files changed, it exits with status 75 and asks you to rerun
the command. It never falls back from a missing explicitly named
prerelease branch to `main`. Local source modifications are never
automatically stashed, discarded or reset.

To edit the contents of a collection rather than select it, use
`./toolkit collection set NAME REPO branch|tag|commit REF`. Apply such edits
with `./toolkit update`. You cannot delete an active local collection.

**Testers:** Choose the `v1.2.1-pre` source collection in menuconfig. You can also build that collection after setup with `./toolkit -c v1.2.1-pre -j4`.

Package installers: Debian/Devuan (**DEB**), Fedora (**RPM**) and macOS (**Homebrew**). Other platforms and optional features may be experimental.

[User installation handbook](https://github.com/PripyatAutomations/rustyrig-doc/blob/main/handbook/01-getting-started.md) · [Packaging internals](packaging/README.md) · [Maintainer notes](doc/)

## Optional packages (Debian/Devuan)

`./toolkit menuconfig` and `./toolkit config` include **Optional packages** choices separate from
required Build-Depends. Each choice explains which feature it enables:

- **libnotify-dev** — optional GTK desktop popups, including script and satellite-pass alerts (build-time SDK).
- **hamradio-files** — offline amateur callsign prefixes and DXCC lookup data.
- **libhamlib-utils** — `rigctl` / `rigctld` testing and troubleshooting.
- **gpsd-tools** — inspect and diagnose GPS/GNSS receivers.
- **rtl-sdr** — `rtl_test` and USB SDR diagnostics.
- **alsa-utils** — `aplay`, `arecord`, and `amixer` for sound-device troubleshooting.
- **gdb**, **strace** — crash and system-call diagnostics.

Unchecked options do **not** remove already installed packages. **Neither
`./toolkit uninstall` nor `./toolkit uninstall --purge` removes optional
Recommends/Suggests packages** selected through menuconfig (including their
SDKs and diagnostic tools). The Debian uninstaller simulates the APT
transaction first and refuses to proceed if any non-RustyRig package would
be removed as a dependency consequence. It never runs `apt autoremove`.
Unlike mandatory build dependencies, these extras are never silently installed. Review with
`./toolkit optional-list`, or explicitly install using
`./toolkit install-optionals`. The guided `./toolkit install` flow also
previews the selected extras and asks for separate confirmation. APT first
simulates the exact transaction with removals disallowed, and the installer
continues using `--no-install-recommends`.

Optional SDK selection does not override source build feature flags; to enable
a particular optional module, also select the appropriate client/server
feature in menuconfig.
