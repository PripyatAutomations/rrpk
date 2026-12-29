# RustyRig v1.2.1 preview gate — Friday, 2027-01-01

**Target:** Friday January 1, 2027. This is a *preview* release showing
the developing module/IC architecture, not a statement that every roadmap
feature is finished. Keep stable `main` source branches unchanged until
the user has built, run, and accepted selected prerelease changes from
`v1.2.1-pre`. rrpk stays on `master`. **Do not run CI or packaging
unless explicitly requested by the user.**

## Blockers to prove, not assumptions

- [ ] `./toolkit install` or the user's selected existing `v1.2.1-pre`
  collection successfully resolves `liblilv-dev`, `lv2-dev` and native
  RustyRig dependencies. Build Debian packages with no missing headers or
  symbols. Run `make test` once the user initiates the build gate.
- [ ] `/usr/libexec/rustyrig/rrlv2dsp --list` finds actual native LV2
  plugin URIs. Confirm separate executable installed beside `fwdsp`.
  GStreamer pages still run in `fwdsp`; LV2 pages use `rrlv2dsp`.
- [ ] GTK LV2 Add selects an installed URI, creates effect/instrument
  variants and public INSIDE pins without hiding missing plugin errors.
  A preview should display unsupported feature messages rather than
  claiming a plugin is running.
- [ ] Place two instances of one LV2 definition. Each has its own worker,
  independently wired PCM/CV/MIDI and control state. No private pin is
  accessible from the parent except through INSIDE.
- [ ] Test normal mono RX chain at 16 kHz, then native 44.1/48 kHz.
  Verify GStreamer still works independently; no implicit resampling or
  hidden TX/PTT routing.
- [ ] Test LV2 fan-out, explicit opt-in mix joins, and an internal
  CV/MIDI edge. Verify invalid clocks, cycles and incompatible symbols
  fail before READY, rather than silently dropping wires.
- [ ] Connect a physical MIDI input alias to a published LV2 MIDI pin;
  verify Note On/Off, CC, All Notes Off at device unplug, no stuck notes.
- [ ] Verify a *MIDI instrument with no PCM input* produces output with
  the 20 ms self-clock and does not go silent under continuous MIDI/CV
  control traffic.
- [ ] Publish a CV/MIDI output on INSIDE and route it to another placed IC.
  Verify unrelated IC instances do not receive it; disconnect safely
  neutralizes held CV and releases MIDI notes.
- [ ] Verify worker kill/restart, graph edit and retarget. No stale PCM,
  control, CV or MIDI output after a retired generation; missing plugin
  states remain inspectable without losing saved wiring.
- [ ] Verify GTK logical scaling/HiDPI, branch pins, click-to-place,
  and page screenshot/export do not regress.
- [ ] Test a brief real RX/TX/PTT session with explicit authorization.
  Worker failure must never key radio or bypass PTT interlocks.

## Explicit preview limitations

Native LV2 currently uses a bounded mono worker schedule. MIDI is
block-timed and short-message only; SysEx, full sample-accurate event
timing, stereo/multiple independent PCM outputs, arbitrary non-LV2
signal execution modules, server-side LV2 activation, Windows/macOS
native host parity, and atomic plugin-state restoration are **not**
release-ready. The shared graph can represent all typed wires within
specialized pages; executing unsupported types still needs appropriate
backend adapters. Don't hide this distinction.

Keep outstanding items as **implemented-unverified**, **active** or
**TODO** in `PROGRESS.md` and the client's
`doc/FEATURE-RECOVERY-CHECKLIST.md`, using the user's actual build/run
findings to promote the statuses. Release tags/branch promotion are
explicit, tested actions—not automatic consequences of these source
commits.
