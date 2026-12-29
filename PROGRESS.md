# RustyRig — Project Progress, Recovery and Historical Backlog

**Last consolidated:** 2026-12-29. **Tracking home:** rrpk `master` (cross-repository coordination). **Development sources:** `v1.2.1-pre`; `main` is for selectively promoted, tester-validated changes. rrpk itself stays on `master`.

This is the **living cross-project backlog**, reconstructed from RustyRig conversations, implementation handoffs, release notes, and repository spot checks spanning March 2025–December 2026, with some gaps in retrieved conversations (especially early 2026). It is **not a claim that every historical conversation or commit was recovered**. Where completion was only reported in a prior discussion, mark it *implemented / verify* rather than *verified*. Keep detailed subsystem engineering logs in their source repos; update this summary when working on them.

## How to maintain this file

- **DONE** = implementation exists and a tester has established it works in the intended environment; **IMPLEMENTED / VERIFY** = committed or previously reported, but complete integration/runtime verification is missing; **ACTIVE** = partially wired / incomplete; **TODO** = requested but not demonstrably implemented; **INVESTIGATE** = historical idea, status unknown, determine whether still wanted/relevant; **REGRESSION** = known failure or behavior to restore.
- Preserve backlog IDs; close with evidence (repository, branch, commit, user test, or link), date, and remaining caveats. Never mark a feature DONE merely because code was committed.
- **Bundle small related tasks** with each implementation pass: when working on routing, also look for wire/UI/switch issues; when working on map, include legend/layer/HiDPI issues; when touching packaging, include install/config/optional-package sanity. Avoid broad unrelated refactors.
- Respect boundaries: no builds/CI unless explicitly requested; the user builds and tests regularly. Patchbay implementations belong in `librustyrig-patchbay`, host neutral for GTK/TUI/rrserver. GStreamer only through `rustyrig-fwdsp`. Modem workers native C/C++ only—no Node/npm/JS/WASM modem bridges. Preserve graph UUIDs/wires/state and PTT safety. Never remove optional system packages during rrpk uninstall.
- Each session: (1) pick 1 primary issue and 1–3 adjacent small issues; (2) confirm actual source state; (3) record commits here; (4) distinguish compile/tester validation; (5) review remaining regressions before promoting to `main`.
- `P0` build/security blocker, `P1` broken core behavior, `P2` functionality/UX incomplete, `P3` roadmap/optional enhancements. These are triage suggestions, not a promise of delivery order.

## Retrospective — origins to current architecture

| Period | Milestones / ideas | Evidence & state |
| --- | --- | --- |
DONE | Mar 2025 — early protocol and audio prototype | One WebSocket for JSON control (CAT/chat/auth) plus binary Opus audio; PipeWire capture after Opus encoder/decoder bring-up; simple HTTP authentication/roles | **Historically evidenced**; verify current transport/audio/auth equivalents rather than resurrecting obsolete code |
DONE | May 2025 — early security review | `rustyrig-fw` audit: authentication robustness, input validation, fixed-size C buffers, Hamlib dependency and security | **INVESTIGATE** modern code audit coverage; never assume old findings still apply |
DONE | Jun 2025 — fwdsp, GTK and cross-platform foundation | PulseAudio/FLAC-in-Ogg stream, WebSocket receiver `appsrc ! oggdemux ! flacdec`, Unix-socket GStreamer bridge and reconnect, UI-independent authoritative user list, GTK frequency-entry GObject type split, Win64/MSYS2 build detection, icon fallback | Multiple prototypes **historically evidenced**; modern implementations **partially present / verify** |
DONE | Jul 2025 — package split | Distinct rrclient/rrserver binaries, Debian **and Arch** packaging, package version/source format and debhelper rules | Debian evolved substantially; **Arch parity needs investigation** |
| Aug 2025 — fine-grained VFO and GTK UX | Digit-by-digit frequency widget, per-digit +/- and Left/Right; Tab/Shift-Tab must exit the control; CAT frequency sync, keyboard focus; cross-platform icon theming | **INVESTIGATE** whether current VFO UX preserves those details |
OUTDATED | Sep–Oct 2025 — local testing and TUI | In-tree execution with `LD_LIBRARY_PATH`/`$ORIGIN` RUNPATH, shared library splitting; ncurses dependency and client UI linkage | **INVESTIGATE** source-tree developer workflow and frontend separation |
| Jan–Jul 2026 — incomplete archive | Not enough project-specific history recovered from this interval to attribute additional ideas confidently | **UNKNOWN — do not invent a feature list** |
| Aug–Sep 2026 — multiplayer radio foundations | Operators, radios and sites, multi-rig CAT/Hamlib, collaborative chat, remote sound, GTK/TUI, `librrprotocol`, KiwiSDR bridging, optional browser UI `rustyrig-www`, recording, file transfers, audit, Yaesu/CAT/PTY, GPS/serial passthrough | Core architecture **implemented / verify**; web parity, FUSE, CAT/serial interoperability **INVESTIGATE** |
| Sep 2026 — transport and DSP lifecycle | Pluggable network backends; native OpenSSL/wslay WebSocket; preserve Mongoose option; QUIC/WebTransport exploratory; fwdsp worker ownership and codec teardown; thin FUSE filesystem exposing state/commands | Much evolved since; **INVESTIGATE** backend completeness, worker shutdown, WebTransport/FUSE |
| Oct 2026 — distributed SDR and authenticated mesh | Signed identity, TLS/WSS, linked stations, resource directories, cross-site grants and room handling; 16-kHz remote SDR RX, waterfalls, remote room chooser, user-defined `-sdr#` rooms; installed-only paths, nested config includes, DB schema/preload | Core flows **implemented / verify**; room naming and multi-VFO audio routing **P2** |
| Nov 2026 — packaging, platforms, modem/audio/UI | Split packaging, debconf, macOS/Windows bring-up, native transport migration; callsign-lookup on demand, GTK/TUI VFO editing, multi-rate audio, KiwiSDR/fwdsp troubleshooting | Many reported fixes **implemented / verify**; macOS build, Windows polish, codec shutdown **P2** |
| Dec 2026 — multi-repository/toolkit | rrpk source collections, menuconfig and plain prompt config, dependency/install/reinstall/uninstall, Debian/Devuan integration, Win64 packages, v1.2.0 release, v1.2.1 prerelease | v1.2.0 **DONE as release milestone**; fresh installs/regression paths **P1/P2** |
| Dec 2026 — patchbay and distributed control | `librustyrig-patchbay`, loadable DSP/modules, switch/trunk/IC, remote routing, RPC/event blocks, TCI, hardware GPIO/MIDI, map layers, signed catalogs, X25519 sealed RPC/MESSAGE | Many commits **implemented / verify**, several substantial missing pieces below |

## Early-project ideas recovered (2025) — verify against current architecture

The oldest RustyRig discussions recovered date to **March 2025**, not only June 2026. Those are useful design requirements, but a 2025 filename or prototype is **not** evidence that today's multi-repository implementation needs restoration. Some older architecture was deliberately superseded (especially GStreamer in GTK, HTTP Basic auth and raw user-array models). Investigate the **behavior** first and retain the modern design boundaries.

- [ ] **EARLY-01 (P2, INVESTIGATE; Mar 18, 2025):** Original unified WebSocket multiplexed CAT/chat/auth JSON and binary Opus audio. Audit current authenticated control+media framing, reconnect, bounded decoding, dispatch and fallback against the original behavior; **do not move GStreamer back into rrclient**. Related: NET-06, RAD-05.
- [ ] **EARLY-02 (P2, INVESTIGATE; Mar 18 / Jun 4, 2025):** PipeWire capture/playback and Ogg-FLAC/Opus receive pipeline, Unix-domain fwdsp bridge, device selection and cleanup on disconnect. Confirm implemented devices/backends via `rustyrig-fwdsp` with live worker/error behavior; close obsolete GTK-owned prototypes as **superseded**, not missing. Related: RAD-05, UI-03.
- [ ] **EARLY-03 (P2, INVESTIGATE; Mar 9 / May 20, 2025):** Early HTTP user auth/password hash/roles and security review of `auth.c` input validation and fixed buffers. Modern policy is TLS1.3/TOFU + SPKI identity/cert auth, no default password after cert enrollment. Review privilege/limit behavior and leftover basic-auth fallbacks; **never recreate weaker auth just to match 2025 UI**. Related: REL-04, NET-02.
- [ ] **EARLY-04 (P2, INVESTIGATE; Jun 19, 2025):** Authoritative user roster independent from GTK: network parser updates user state, GTK/TUI render separate views, correct remove/rename/disconnect and snapshots. Modern `rrclient/userlist.c` exists on `v1.2.1-pre`; check whether it is still truly frontend-neutral, consistent over mesh, and leak-free. Related: PB-10, UI-02.
- [ ] **EARLY-05 (P2, INVESTIGATE; Jun 11 / Aug 7, 2025):** Digit-by-digit GTK VFO editor and GObject type definition discipline. Left/Right should change digits, Tab/Shift-Tab should leave entire frequency widget, plus/minus should increment selected place, and CAT/WS updates must not steal focus or race user edits. Related: UI-01, RAD-07.
- [ ] **EARLY-06 (P3, INVESTIGATE; Jun 20–21, 2025):** Cross-platform MSYS2/MinGW detection and GTK themed/local/embedded icon fallback; original examples `rrclient-userlist` and `rustyrig`. Verify Windows installer/theme/icon resource, Linux desktop icon resolution, and HiDPI scale. Related: UI-01/03.
- [ ] **EARLY-07 (P2, INVESTIGATE; Jul 3, 2025):** Separate rrclient/rrserver Debian **and Arch Linux** packages; packages should allow GTK and TUI to coexist. Check whether Arch PKGBUILDs exist, package dependencies/service integration are current, and no binary paths conflict. Related: PKG-05, PB-10.
- [ ] **EARLY-08 (P3, INVESTIGATE; Sep 13 / Oct 13, 2025):** Run an uninstalled build from its source directory with correct `$ORIGIN`/library lookup and frontend TUI symbol isolation. Verify developer smoke testing works without system package install and that GTK/TUI imports remain clean. Related: REL-01, PKG-01.
- [ ] **EARLY-09 (P2, INVESTIGATE; Aug 22–23, 2026):** Later early UI details: VFO docking/top placement, chat input history, window 1–10 shortcuts, PTT Alt+Enter and Ctrl modifier, `/help` shared registry, typed dict/JSON numeric CAT fields, configurable `ui.font.*`. Inspect current code and restore missing affordances only where not superseded. Related: UI-01/02, PB-10, NET-06.
- [ ] **EARLY-10 (P3, INVESTIGATE; Aug 29, 2026):** Developer tooling `get-func`: function-specific extraction of referenced macros/types/globals (including initialized globals), without recursive call graph. Validate whether the tool exists and whether its narrow scope is still useful in C refactors; keep out of critical-path work.
- [ ] **EARLY-11 (P2, INVESTIGATE; June 2026 gap):** Locate missing first-half-2026 RustyRig project handoffs, older changelog milestones or README proposals as they surface; add only source-grounded requests and mark replacement/supersession separately. Do not conflate unrelated PBX/FreeSWITCH June 2026 discussions with RustyRig roadmap items.

### How recovered ideas should guide development

For every old item, inspect the current implementation before creating work: **verified present → DONE with evidence; partially present → ACTIVE with exact missing behavior; intentionally replaced → SUPERSEDED with replacement; still worthwhile → TODO; unclear → INVESTIGATE.** Prioritize completing affordances (keyboard focus, per-client state, system packaging, unattended recovery) over rebuilding historical prototypes.

Suggested micro-bundles:
- **VFO/UI pass:** EARLY-05 + EARLY-06 + EARLY-09 + UI-01 (keyboard tab/focus, icons, hotkeys, HiDPI).
- **Networking/crypto pass:** EARLY-01 + EARLY-03 + NET-02/03 (authenticated framing, bounded payload, no insecure fallback).
- **Audio/worker pass:** EARLY-02 + RAD-05 + REL-03 (device integration, worker cleanup, reconnect).
- **Packaging pass:** EARLY-07 + EARLY-08 + PKG-01/05 (Arch, TUI coexistence, in-tree execution).
- **Model/TUI pass:** EARLY-04 + PB-10 + UI-02 (user roster/state separated from displays).
- **Tools maintenance:** EARLY-10 only while working on native C code audit tooling.

## Release / validation gates (P0–P1)

- [ ] **REL-01 (P0, IMPLEMENTED / VERIFY):** Rebuild and run newly integrated `v1.2.1-pre` components on GTK client + rrserver; fix fresh compiler/link/runtime errors, packaging dependencies and module `dlopen` symbols. Historical blockers: `rr_map_psk_free` export, Make recipe `$'` quoting, GeoJSON nested path truncation, rrpk `librustyrig-patchbay-audio` external-APT resolution. Do not assume fixes are verified until the user's next run.
- [ ] **REL-02 (P1, ACTIVE):** Patchbay module migration completion; remove obsolete builtin copies and SDK-less fallbacks, verify all block kinds (switches, mixers, utility DSP, resamplers, indicators, generators, recorders, transports, modems), GTK/TUI/server parity.
- [ ] **REL-03 (P1, ACTIVE):** Hot-swap without process restart: safe graph quiescence, rollback, persistent UUIDs/state/wires, missing-block recovery, `Restore Block`, PTT freeze/interlocks, defer changes while transmitting.
- [ ] **REL-04 (P1, ACTIVE):** End-to-end **signed + sealed mesh control** across two and three upgraded rrservers: X25519 identity persistence/ownership, signed catalog key pinning/rotation, AES-GCM tamper, replay, missing-key fail-closed, graph-RPC request/reply, remote config catalog/privacy; inspect transit logs for plaintext. The December implementation is **not yet integration-tested**.
- [ ] **REL-05 (P1, TODO):** Validate each rrpk package and install path (fresh Ubuntu/Debian/Raspberry Pi OS/Devuan, upgrade, interrupted install, offline sources, minimal terminal, uninstall). Verify no optional package removal, no `apt autoremove`, service startup/debconf sequence.
- [ ] **REL-06 (P1, TODO):** Audit `v1.2.1-pre` branch state across ALL selected source repos before promotion; select tested commits for `main`, never wholesale promote unverified patchbay/crypto changes. rrpk remains master. Maintain/quarantine tests only explicitly requested and retire v1.2.0 temporary quarantine.

## Patchbay, audio graph and editing (bundle with adjacent UI fixes)

- [ ] **PB-01 (P1, REGRESSION):** Switch 1→N / N→1, A/B: one negotiated data signal type per instance (PCM/CV/etc.), separate SELECT CV input/widget/dropdown/script, stable spare/numbered pins, no fixed eight visible, grow downward, reject mixed types, valid fan-out and modem input wiring.
- [ ] **PB-02 (P1, REGRESSION):** Spare-pin diagonals, phantom/wandering junction dots, wires crossing unnecessarily, dangling wires after block deletion/readdition, reconnect to consumers, no unrelated resamplers auto-inserted, move labels above controls, remove obsolete gain slider.
- [ ] **PB-03 (P1, ACTIVE):** AUTO sample rate for all relevant DSP; HQ 44.1/48 kHz and LQ 16 kHz, no hard-coded 48k, no hidden resampling; pause graph for clock changes and show dashed red incompatible wires. Beep Buster HQ/BYPASS state; verify mono L/R fan-out and output to both channels.
- [ ] **PB-04 (P2, ACTIVE):** IC definitions/instances: one reusable interior definition and **one separate IC instance per placement**, conversion confirmation, proper pin export/labels, nested editing, stable reload/state and scripting; move Convert Page to IC under Add > Special.
- [ ] **PB-05 (P1, REGRESSION):** All blocks click-to-place (including paired trunks), keep selection until explicit click-release, pan and zoom without accidental drop, click-to-place regression tests, persist across restarts.
- [ ] **PB-06 (P2, ACTIVE):** Routing UI: compact toolbar, Find Block search Ctrl-F/F3, page-scoped search default, page colors, Remote tab on far right; wire-end A/Z callouts collision-free, HiDPI fonts/spacing, correct L-inside/R-outside, context menus, confirmation dialogs, clipboard/PNG whole-graph capture with grid/theme.
- [ ] **PB-07 (P2, ACTIVE):** LV2 browser empty or too large on HiDPI; plugin discovery/host modules, shrinkwrapped responsive dialogs, drag/drop and runtime behavior.
- [ ] **PB-08 (P1, ACTIVE):** Remote Trunk MESSAGE/RPC status/health (connected, peer, key verified, signed/encrypted, timeout, error), negotiated PCM transport, fwdsp codec worker lifecycle, incompatible-rate behavior, kbit/s estimates, reconnection. Distinguish *working RPC transport* from unfinished PCM transport.
- [ ] **PB-09 (P2, TODO):** CV SELECT rich widget, logic-gate and LED/voltmeter properties, generator output to any suitable PCM pin, persistent counters including zero instead of missing placeholders.
- [ ] **PB-10 (P2, TODO):** TUI feature parity for routing editors, graph controls, properties, missing-module visibility, remote administration; all modules must remain GTK-independent.

## Mesh, identities, administration and remote services

- [ ] **NET-01 (P1, ACTIVE):** Finish full protocol-profile baseline: current full RustyRig is oldest supported full protocol; remove redundant feature-gating in full-peer paths without breaking hardware/service readiness and grants. LWP (ESP32-class) is future **explicit** restricted profile, never a silent downgrade.
- [ ] **NET-02 (P1, ACTIVE):** Signed catalog/resource snapshots and explicit live subscriptions; verify ownership, revision, signer enrollment, anti-replay, key rotation/revocation and destination-side method grants across multi-hop connections. No auto-execution of arbitrary scripts/PTT.
- [ ] **NET-03 (P1, ACTIVE):** Secure remote RPC, MESSAGE trunks, per-message `secure` flag, default checkbox, script API, symmetric encrypted replies and status; implement fail-closed behavior, bound message size, authenticated context and replay tests. Extend audited admin privacy to every operation that carries sensitive data.
- [ ] **NET-04 (P2, ACTIVE):** Minimal debconf-generated rrserver bootstrap (domain, station.name, callsign/grid, ACL), preserve optional static configs/overrides permanently; persistent SQLite defaults, signed catalog admin-only discovery; Config > Remote validated editor and staged/restart semantics. Test real permissions and secrets never leaking.
- [ ] **NET-05 (P2, TODO):** Cross-server graph backtrace/trunk tracing and server RPC method discovery, explicit receive/service subscriptions, versioned graph snapshots, scripting for routing + repeater and TDoA distributed workloads.
- [ ] **NET-06 (P1, INVESTIGATE):** Native non-Mongoose WebSocket/TLS transport completeness, reconnect, signed identities and certificate enrollment, invitation redemption, WebTransport/QUIC exploration; confirm current default backend before modifying.
- [ ] **NET-07 (P2, TODO):** TX/PTT ownership lease, safe half-duplex talkback and PTT interlock across remote rooms, direct/proxy voice route, no duplicate stream workers; retain authenticated user-level authorization.
- [ ] **NET-08 (P3, TODO):** Define LWP minimal message/catalog/control subset for ESP32 or small embedded nodes, separate explicit handshake, restricted capability and trust gateway; **never** treat an old/full peer as LWP.

## SDR, radios, TCI, DSP and modems

- [ ] **RAD-01 (P1, REGRESSION):** SDR room naming `-sdr#`, correct room chooser, remove extra Resource Explorer tree layer, RX-only arbitrary SDR VFO assignment, simultaneous multiple headphone/audio destinations; remove orphan legacy rooms safely.
- [ ] **RAD-02 (P1, ACTIVE):** TCI backend/listener: multiple rigs/vRig bind/port/WSS, discovered room pins, RX/TX audio and IQ/waterfall, sample rates and demand subscriptions; TCI/SDR interoperability and AM demodulation regression.
- [ ] **RAD-03 (P1, REGRESSION):** Modem worker discovery/restart after reinstall, renamed modules/ABI, modem tab duplicate numbering, SSTV terminal tab, FT8 decode count/rate regression, input routing from switches, decoder frequency propagation.
- [ ] **RAD-04 (P2, ACTIVE):** Native modems: FT8/FT4/WSPR/JT65/JT9, APRS 1200/9600 and KISS, WEFAX/SSTV, NAVTEX/SITOR, MFSK, Olivia/THOR/THROB, RTTY/CW, ARDOP, HFDL/POCSAG/ACARS/DMR RX/RSID. Inventory actual shipped workers and tests; native C/C++ only.
- [ ] **RAD-05 (P2, ACTIVE):** GStreamer strictly in fwdsp, TX codec startup/prewarm/teardown, resampler clock quality, PCM 16k/HQ 44.1/48k, voice stream counters and recording/playback; review lingering worker/encoder on codec NONE.
- [ ] **RAD-06 (P2, TODO):** DSP/SDR site-local IQ processing and FFT to compact waterfall rows; WAN only compressed voice/control/waterfall (not raw IQ by default), optional server-side streaming policies, automatic network adaptation and multi-VFO.
- [ ] **RAD-07 (P2, INVESTIGATE):** Hamlib supervised worker per physical rig, rigctld/CAT emulation, serial/PTY passthrough and timeout/leak cleanup; pin/owner/lease model and native worker IPC verification.
- [ ] **RAD-08 (P2, INVESTIGATE):** SDR directory sources and caching: Kiwi/WebSDR, SpyServer, favorites, receiver map integration, stable SDR markers/room lifecycle, live waterfall fwdsp troubleshooting.

## Maps, geospatial layers and weather

- [ ] **MAP-01 (P1, ACTIVE):** Every connected rig and local SDR should create its map marker; accurate geolocation/callsign lookups, rig-to-spot great-circle/path lines; treat SDRs and conventional rigs identically.
- [ ] **MAP-02 (P2, ACTIVE):** Measure tool: short/long-path great-circle distances, multi-point editable measurement, stop on double-click, move stopped points, add/remove points from context menu, drag-to-reorder point list, clear/continue measurement; show miles and km preferred first.
- [ ] **MAP-03 (P2, ACTIVE):** Layer cache/refresh per source, refresh/backoff policy, persistent opacity/order, drag-and-drop reorder, min-marker-scale below current floor, slim floating layer panel with vertical scroll, slow mousewheel sliders, map canvas Settings/Layers menus.
- [ ] **MAP-04 (P2, ACTIVE):** foF2/MUF, lightning, PSK Reporter, repeater directory sources (working adapters vs placeholders); weather, land/sea surface temperatures and colored gradients, geomagnetic/space weather, path/solar/antisolar subpoint/rings, quake icon distinct from FT8.
- [ ] **MAP-05 (P2, TODO):** API Keys config directory: disable locked layers with `API Key Reqd` until configured; Weather Underground and WeatherWise only if supported public APIs exist. Never present fake live layers.
- [ ] **MAP-06 (P2, ACTIVE):** HiDPI legend/labels, marker/icon sizing, date/last-decode metadata, saved marker notes/right-click callsign lookup, country names, global wrapping/pole handling, frequency plus derived band.

## Hardware, UI and cross-platform

- [ ] **HW-01 (P2, ACTIVE):** GPIO controller one block/chip, real GPIO labels, direction/bias/pull/safe/active-low, CV/logic graph wiring, eventual GPIO mux and I2S/Radioberry/sbitx hardware modules.
- [ ] **HW-02 (P2, TODO):** USB MIDI/control surfaces and keyboards using host-neutral client/server module; Linux/Windows/macOS backends, learn/control mapping, scripting and reusable graph nodes.
- [ ] **UI-01 (P2, ACTIVE):** GTK/TUI HiDPI logical-size policy, dialogs shrinkwrap and clamp to monitors, font/icon readability, server picker flash/scroll/selection, configuration panel and toolbar consistency.
- [ ] **UI-02 (P2, TODO):** Files, recorder waveform/player/browser, PTT/audit logs, chat/history, script UI widgets/dialogs, user/source search and settings-state persistence. Verify actual status before closing.
- [ ] **UI-03 (P2, TODO):** Win64 NSIS, fonts and dark-mode theme, GStreamer/fwdsp packaging, native Windows sound/serial behavior; macOS initial port/rebuild/paths and native plugin consistency.
- [ ] **UI-04 (P3, INVESTIGATE):** Browser `rustyrig-www` parity with native C client: frequency/VFO/CAT/chat/auth/routing, documentation/comments mapping C↔JS; decide which modern graph features belong in WebUI.
- [ ] **UI-05 (P3, INVESTIGATE):** FUSE state/control filesystem (`/rustyrig/status`, rig frequency/mode/PTT, CAT and events) as thin adapter over existing API; optional later CUSE/PTTY compatibility. Not confirmed implemented.

## rrpk, packaging, release engineering

- [ ] **PKG-01 (P1, ACTIVE):** Verify complete `./toolkit install` newcomer journey: detect platform, optional config prompts when whiptail absent/small terminal, preserve existing choices, correct source-collection update, install deps then build/install in dependency order, debconf prior to service launch.
- [ ] **PKG-02 (P1, ACTIVE):** Internal patchbay modules all excluded from external APT dependency requests; source package builds produce correct core/dev/audio/dsp modules; `./toolkit deps-list` and optional packages preview handle already installed/out-of-repo packages cleanly.
- [ ] **PKG-03 (P1, ACTIVE):** Optional `Recommends/Suggests` feature descriptions, optional API tools/dependencies, explicit install consent; uninstall **must not** remove these OS packages and no `apt autoremove`.
- [ ] **PKG-04 (P2, TODO):** Stable release collections (moving `dev`, `v1.2.1-pre`, versioned tags), `./toolkit -c <collection> -jN` picks fresh commits, clean update guards and prompt before sudo, debug symbols and build load control; clear, helpful errors.
- [ ] **PKG-05 (P2, ACTIVE):** Source split package metadata, Debian/Devuan systemd/SysV startup, Windows/macOS packaging, old monorepo migration/obsolete config cleanup, callsign-lookup config ownership, service restart ordering and package sanity.
- [ ] **PKG-06 (P2, TODO):** Remove stale tests/obsolete Mongoose assumptions, temporary quarantine and source-file references; tester-driven validation and optional CI only upon explicit request.

## Forgotten / older ideas: validate relevance before implementing

- [ ] **HIST-01 (P3, INVESTIGATE):** FUSE control/status filesystem, `/dev` CAT/PTTY bridge, external scripting integration beyond RustyScript; confirm whether existing native interfaces now supersede this.
- [ ] **HIST-02 (P3, INVESTIGATE):** WebUI `rustyrig-www` parity and a browser-hosted graph viewer/editor; ensure client core/shared schemas rather than duplicate protocol implementations.
- [ ] **HIST-03 (P3, INVESTIGATE):** Native TLS/WebSocket pluggability vs optional Mongoose/QUIC/WebTransport research; determine whether any disabled backend still blocks connections.
- [ ] **HIST-04 (P3, INVESTIGATE):** Yaesu CAT emulation, `rigctld`, serial/GPS passthrough, USB MIDI/control surfaces, station scripts; confirm complete inbound/outbound security model.
- [ ] **HIST-05 (P3, INVESTIGATE):** Offline site scheduling/automation, distributed repeater/TDoA applications, remote script events, persistent recording scheduling, file sharing and audit/event export.
- [ ] **HIST-06 (P2, INVESTIGATE):** Old WebSDR room/database cleanup and orphan cleanup; cross-site grant bootstrap, time-skew alerting, certificate invitation enrollment, secure identity provisioning.
- [ ] **HIST-07 (P3, INVESTIGATE):** Native IQ oscillator/experimental TX lease/voice monitor routing, PTT worker cleanup, optional Mac sound backend, waveform/player and external SDR server interoperability.

## Implemented milestones awaiting final closure

These are historical **commits/features reported or inspected**, not blanket acceptance-test claims.

- [x] **MILE-01:** Split multi-repository sources/toolkit with moving prerelease collection; separate `rustyrig-client`, `rustyrig-rrserver`, `librustyrig`, `librustyrig-patchbay`, `rustyrig-fwdsp`, modem repos and rrbridge. **Milestone achieved**; package/install integrity still separately tracked.
- [x] **MILE-02:** Released RustyRig **v1.2.0** (2026-12-25). **Release fact**, not a guarantee that all prerelease features were present.
- [x] **MILE-03:** Established signed catalog/TOFU identity architecture and remote resource/event foundations; later added per-node X25519 encryption identity and AES-GCM sealed envelope on prerelease. **Architectural milestone**; negative and multi-hop tests remain REL-04.
- [x] **MILE-04:** Began modular patchbay core and headless loadable blocks, Remote Routing, MESSAGE/RPC blocks, reusable IC definitions. **Foundation achieved**; migration/polish remains PB-01–10.
- [x] **MILE-05:** Built broad native DSP/modem/map and SDR capability and cross-site connected-radio workflows, including early TCI, catalogs and recording integration. **Foundation achieved**; per-feature status stays in RAD/MAP tickets.
- [x] **MILE-06:** Introduced rrpk prompt-based `./toolkit config` alongside `menuconfig`, source collections and optional-package selection. **Feature committed**; install/tester validation remains PKG-01–04.

## Next bundled work packages

1. **BUILD / PACKAGING:** REL-01 + PKG-01/02 + EARLY-07/08: next tester build error, Arch/TUI coexistence, link/headers, developer in-tree run and dependency graph.
2. **GRAPH / SWITCHES:** PB-01/02/03 + PB-05/06: switches, spare pins, AUTO rates, click-to-place, wire callouts.
3. **MODULE RECOVERY:** REL-02/03 + RAD-03 + PB-07: missing modules, modem workers after reinstall, LV2 discovery.
4. **MESH / REMOTE:** REL-04 + NET-01/02/03/04 + PB-08: signed/sealed messages, remote config privacy, RPC status, optional full-profile cleanup.
5. **MAP:** MAP-01–06: SDR markers, distance/measurement and layers/cache/source-adapter UX.
6. **PLATFORMS:** PKG-05 + UI-01/03 + HW-02: portability, installer, MIDI devices and HiDPI.

## Update log

- **2026-12-29 (local IC running-path audit and fixes):** Verified source path: `rustyrig-client/v1.2.1-pre` `rrclient/audio.c` already starts `ic.runtime.c`, publishes PCM, and uses existing native fwdsp workers; **do not invent a second local IC host**. Commits `08a26cf4`, `9db8d5c9`, `1014d7af`, `72db8dd1`, `be3f398c`, `a6b2b855`, `a05ce170`: admit legacy LV2-only IC pages; reconcile definition retargets at equal revision and changed compiled recipes; add public-control dispatch to revision-matched live instance on core thread; invalidate queued PCM on worker replacement; prime live appsrc with bounded silent 20 ms to break READY/input deadlock; suppress warm-up and retired-worker output before route publication; document manual smoke acceptance. No builds/CI/package or user test. The **server** currently exposes IC host snapshots/staged native modules but no confirmed fwdsp Gst/LV2 activation; multi-output taps and runtime control UI/scripting remain OPEN.
- **2026-12-29 (test gate integration):** `librustyrig/v1.2.1-pre` `0dc8bfbf`: standard `make test` now depends on both new IC recipe and supervisor-mocked runtime bridge tests. User plans one full build/test later; not run here.
- **2026-12-29 (compiled IC → native fwdsp worker bridge):** `librustyrig/v1.2.1-pre` `f6d1b86f`, `bed5e29c`, `c13e546c`, `7cf053af`, `899b68c1`, `39a1371a`: new `libfwdspmgr/compound.runtime.h` explicitly compiles one linear Gst/LV2 IC definition and uses existing native-rate `fwdsp_audio_native_processor_start`/ready/write/property/stop API, per-placement processor ID; property aliases target actual stable worker element names (not rrnN preview aliases); stale definition revisions block controls. Added supervisor-mocked `make test-compound-runtime` regression target. **Not yet connected to client/server graph activation or PCM callback routing**; multibranch/taps still pending. No build, CI, packaging or runtime verification.
- **2026-12-29 (fwdsp IC worker recipe):** `librustyrig/v1.2.1-pre` `b3d16446`, `8cae2819`, `4cca5e10`, `61575612`, `d0459545`, `ca3a7a5e`, `1b77cc91`, `105c2764`: conservative linear mono S16 IC worker recipe now accepts mixed Gst and Gst-resolved LV2 factories, also legacy LV2-only definitions. Verifies declared PCM wire types/rates rather than trusting pad labels, and rejects unknown AUTO clock instead of silently defaulting to 16 kHz. Standalone headless `make test-compound-worker-recipe` target added but NOT run. Multi-pad branches/taps, live worker lifecycle, CV/property bindings, and provider catalog validation at activation remain open.
- **2026-12-29 (GStreamer/LV2 graph compiler hardening):** `librustyrig/v1.2.1-pre` `92cd6bc5`, `845c920e`, `1083a570`, `8e93dfee`, `8c99da7f`, `56b5e19b`, `2d768ab8`: generated links cross-check declared typed ports and clocks; regressions cover explicit tee vs invalid shared-pad fanout and malformed Gst pad IDs. Added read-only path -> generated element alias lookup for instance-private worker controls/taps, rejecting unknown names and unresolved LV2 URIs. No build/CI; Gst runtime parser, fwdsp worker lifecycle, property/tap binding and destination factory discovery remain unverified/open.
- **2026-12-29 (IC Gst/LV2 execution-domain groundwork):** `librustyrig/v1.2.1-pre` `62f71260`, `7b358652`, `d97bc042`, `8c3a165b`, `e302c056`: GStreamer page now accepts both `gst` and resolved `lv2` nodes, pipeline generator handles both, rejects raw LV2 URIs, and legacy LV2 host identity remains unchanged. `rustyrig-client/v1.2.1-pre` `ba233b74`, `0b218a1d`, `ba2b2ae4`, `9ad57b4c`, `92dfbc6e`, `c9aa032f`: exposed-property editor enabled on specialized pages; Add > GStreamer / Add > LV2 uses Gst factory catalog and discovers pads. Worker launch/validation, real taps, CV live binding, mixer execution and manual build remain OPEN. Tests committed but not executed; CI off.
- **2026-12-29 (IC reload coverage):** `librustyrig/v1.2.1-pre` `8a03f683`: extended compound serialization regression to check that LV2/GNU Radio exposed control aliases survive catalog parse and still resolve to distinct instance-qualified native paths. Source regression added but unexecuted; worker binding not yet proven.
- **2026-12-29 (IC control discovery):** `librustyrig/v1.2.1-pre` `b0afe529`, `113a00bf`, `f2eb8feb`, `17cb9230`: read-only specialized IC promoted-property inventory, negative lookup checks, regression assertions for distinct placement-qualified LV2/GNU Radio control targets. Public graph/worker contract only; actual fwdsp backend binding and one-pipeline-per-instance runtime remain TODO/verification. No builds or CI.
- **2026-12-29 (IC/LV2 control model):** `librustyrig/v1.2.1-pre` `b5a58066`, `7698998a`, `35e68232`: specialized LV2/GStreamer/GNU Radio IC definitions can promote native plugin-property aliases (with foreign/missing-target checks); added headless regression assertions. The existing parent execution plan still exposes one opaque host per placement. Worker-side per-instance property binding, pipeline execution, save/restart, and user build verification remain OPEN under PB-04/PB-07. No build or CI run.
- **2026-12-29 (second archival pass):** Extended history back to March–October **2025**; added EARLY-01–11 and year-specific timeline. Recovered UI roster separation, early audio/Opus/PipeWire/fwdsp, VFO keyboard and icon details, Arch packaging, source-tree run, typed CAT JSON and developer tools. June 2026 project conversations remain incompletely retrievable; statuses are INVESTIGATE, not fabricated completion claims. No builds/CI.
- **2026-12-29:** Historical backlog consolidated from prior discussions (Aug–Dec 2026), recent feature-recovery lists and current repo spot checks. No builds/CI. Items tagged INVESTIGATE or IMPLEMENTED / VERIFY intentionally remain open until code/test evidence confirms closure.

Also https://github.com/PripyatAutomations/rustyrig-client/blob/v1.2.1-pre/doc/FEATURE-RECOVERY-CHECKLIST.md
