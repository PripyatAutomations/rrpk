# RustyRig — Project Progress, Recovery and Historical Backlog

**Last consolidated:** 2026-12-29. **Tracking home:** rrpk `master` (cross-repository coordination). **Development sources:** `v1.2.1-pre`; `main` is for selectively promoted, tester-validated changes. rrpk itself stays on `master`.

This is the **living cross-project backlog**, reconstructed from RustyRig conversations, implementation handoffs, release notes, and repository spot checks spanning approximately August–December 2026. It is **not a claim that every historical conversation or commit was recovered**. Where completion was only reported in a prior discussion, mark it *implemented / verify* rather than *verified*. Keep detailed subsystem engineering logs in their source repos; update this summary when working on them.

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
| Aug–Sep 2026 — multiplayer radio foundations | Operators, radios and sites, multi-rig CAT/Hamlib, collaborative chat, remote sound, GTK/TUI, `librrprotocol`, KiwiSDR bridging, optional browser UI `rustyrig-www`, recording, file transfers, audit, Yaesu/CAT/PTY, GPS/serial passthrough | Core architecture **implemented / verify**; web parity, FUSE, CAT/serial interoperability **INVESTIGATE** |
| Sep 2026 — transport and DSP lifecycle | Pluggable network backends; native OpenSSL/wslay WebSocket; preserve Mongoose option; QUIC/WebTransport exploratory; fwdsp worker ownership and codec teardown; thin FUSE filesystem exposing state/commands | Much evolved since; **INVESTIGATE** backend completeness, worker shutdown, WebTransport/FUSE |
| Oct 2026 — distributed SDR and authenticated mesh | Signed identity, TLS/WSS, linked stations, resource directories, cross-site grants and room handling; 16-kHz remote SDR RX, waterfalls, remote room chooser, user-defined `-sdr#` rooms; installed-only paths, nested config includes, DB schema/preload | Core flows **implemented / verify**; room naming and multi-VFO audio routing **P2** |
| Nov 2026 — packaging, platforms, modem/audio/UI | Split packaging, debconf, macOS/Windows bring-up, native transport migration; callsign-lookup on demand, GTK/TUI VFO editing, multi-rate audio, KiwiSDR/fwdsp troubleshooting | Many reported fixes **implemented / verify**; macOS build, Windows polish, codec shutdown **P2** |
| Dec 2026 — multi-repository/toolkit | rrpk source collections, menuconfig and plain prompt config, dependency/install/reinstall/uninstall, Debian/Devuan integration, Win64 packages, v1.2.0 release, v1.2.1 prerelease | v1.2.0 **DONE as release milestone**; fresh installs/regression paths **P1/P2** |
| Dec 2026 — patchbay and distributed control | `librustyrig-patchbay`, loadable DSP/modules, switch/trunk/IC, remote routing, RPC/event blocks, TCI, hardware GPIO/MIDI, map layers, signed catalogs, X25519 sealed RPC/MESSAGE | Many commits **implemented / verify**, several substantial missing pieces below |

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

1. **BUILD / PACKAGING:** REL-01 + PKG-01/02: next tester build error, link/headers, dependency graph and smoke-checks.
2. **GRAPH / SWITCHES:** PB-01/02/03 + PB-05/06: switches, spare pins, AUTO rates, click-to-place, wire callouts.
3. **MODULE RECOVERY:** REL-02/03 + RAD-03 + PB-07: missing modules, modem workers after reinstall, LV2 discovery.
4. **MESH / REMOTE:** REL-04 + NET-01/02/03/04 + PB-08: signed/sealed messages, remote config privacy, RPC status, optional full-profile cleanup.
5. **MAP:** MAP-01–06: SDR markers, distance/measurement and layers/cache/source-adapter UX.
6. **PLATFORMS:** PKG-05 + UI-01/03 + HW-02: portability, installer, MIDI devices and HiDPI.

## Update log

- **2026-12-29:** Historical backlog consolidated from prior discussions (Aug–Dec 2026), recent feature-recovery lists and current repo spot checks. No builds/CI. Items tagged INVESTIGATE or IMPLEMENTED / VERIFY intentionally remain open until code/test evidence confirms closure.
