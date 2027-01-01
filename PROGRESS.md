# RustyRig — Project Progress, Recovery and Historical Backlog

**Last consolidated:** 2026-12-30. **Tracking home:** rrpk `master` (cross-repository coordination). **Development sources:** `v1.2.1-pre` (preview) and `main` (promoted baseline). On December 30 the user confirmed the integrated sources build and explicitly authorized full preview→main promotion. rrpk itself stays on `master`.

This is the **living cross-project backlog**, reconstructed from RustyRig conversations, implementation handoffs, release notes, and repository spot checks spanning March 2025–December 2026, with some gaps in retrieved conversations (especially early 2026). It is **not a claim that every historical conversation or commit was recovered**. Where completion was only reported in a prior discussion, mark it *implemented / verify* rather than *verified*. Keep detailed subsystem engineering logs in their source repos; update this summary when working on them.

## Static GStreamer catalog caching and SDR refresh presentation (SOURCE IMPLEMENTED / VERIFY)

- `rustyrig-rrserver/v1.2.1-pre` `bff1f535`, `abc2b4a3`, `1ebfce92`: separate static GStreamer inventory scan from 30-second/dirty relay collection. Reuse locally owned inventory rows and their finalized signatures when current owner/domain/key match; compare sorted factory-name SHA256 on hourly scans, retain previous inventory on failed scan with five-minute retry, invalidate on rehash with follow-up after worker's 60-second cache expires. Initial peer catalog remains complete. Verify changed/unmodified inventories, peer reconnect, signing identity changes, removal and rehash. No immediate filesystem watcher; interval chosen as one hour.
- `rustyrig-client/v1.2.1-pre` `0e1c38a2`, `fe7004b5`, `5daa85a4`: avoid intermediate idle events between sequential public directory downloads, hold GTK backing rows/tree and TUI projection until final idle snapshot, show 'Please wait, updating directories!', gate list interactions and coalesce changes. Cached opens remain immediate; verify multiple providers, failure/cancel, selection/scroll and cached-only open. No build/test/CI or promotion.

## Decode-time receiver location and history provenance (SOURCE IMPLEMENTED / VERIFY)

- D02/D03 partial: `rustyrig-client/v1.2.1-pre` `a372b19f`, `678334ca` capture a validated Maidenhead locator from the receiver directory or the owning server's VFO/rig descriptor, never the operator's default station grid, and publish captured identity/grid to script events. `9452ebc7`, `98e44ae1` extend the origin-aware insert API and additive SQLite schema for spots, raw_decodes and observations; unknown/invalid locators remain empty. `313ae0e3` uses saved locator centers for historical map paths, details and hover even after disconnect; live source matching selects color only. `7a4002c4`, `3497a4e6` add persistence and historical path regression coverage. Verify builds, database migration, live and disconnected historical spots, raw opt-in and script consumers. Coordinates are approximate locator centers, not exact GPS fixes, and metadata is sampled when the decoder emits output rather than for each PCM frame. Legacy rows without captured grid cannot reconstruct historical distances. Remote decoder producers, full selector/IC and cross-trunk source tracing remain open. No builds/tests/CI or main promotion.

## Decode-time receiver identity (SOURCE IMPLEMENTED / VERIFY)

- D02/D03 partial: `rustyrig-client/v1.2.1-pre` `48ad15bd`, `a3f239ff`, `c7e985ff`, `8b5d6ddf` capture local online VFO receiver URL or authenticated remote stream's confirmed receiver URL/profile+room in local modem text/APRS decode event, alongside frequency. `4fbc3ff3`, `0a8fd3df` add atomic origin-aware spot/APRS inserts and additive receiver_origin SQLite column; old rows and ordinary inserts have unknown origin. `e09eeaea` uses captured identity in historical spot path grouping and marker detail/hover matching, without retracing a reused graph socket. `c30decff`, `300c17d8` extend storage and map source-contract regressions. Verify live local/remote decoded paths, rewiring, VFO reuse, old database upgrade, reopen and unresolved decode behavior. Coordinates still derived from presently located receiver, not captured at decode time; old rows cannot recover their origin, raw logs and observation feed still retain original stream ID, remote decoder producers and full IC/trunk provenance remain open. No build/test/CI or main promotion.

## Modem and map source attribution (SOURCE IMPLEMENTED / VERIFY)

- D02/D03 partial: `rustyrig-client/v1.2.1-pre` `5cf2146f` looks up modem RF frequency in the actual RX stream's authenticated native profile context, checks availability, and avoids guessing A/B, N-way or stereo multi-input tuning. `5030f290` removes single-located-receiver fallback and unqualified rig-room comparison from map path/distance matching, requires resolved identity, reports unknown distance when unresolved, and prevents the map utility shortcut guessing input A for ambiguous selectors. Existing map spot records retain stream IDs and resolve against current graph; immutable decode-time source metadata, full selector/IC/remote-trunk provenance and cross-server trace protocol remain open. Verify background-server decodes, unknown/ambiguous paths, local and remote receiver markers, no false lines. No builds/tests/CI or main promotion.

## PCM producer provenance hardening (SOURCE IMPLEMENTED / VERIFY)

- D01/D02/D03 foundation: `librustyrig/v1.2.1-pre` `92491aa8` excludes inactive saved legacy PCM links from the shared origin collector, validates typed-wire bounds, and detects reachable cycles using bounded topological traversal (including typed PCM, excluding control). Candidate roots are retained but unresolved cycles override a misleading single-candidate result. `495f8751` adds regression cases to existing graph-downstream test for inactive versus live ancestry, channel filtering, ambiguous inputs, legacy/typed feedback and invalid bounds; `7507a301` documents candidate-only semantics. Existing downstream clock negotiation still follows inactive saved templates intentionally. No cross-server trace schema or remote source metadata yet; typed sockets do not carry legacy L/R masks, and normal/bypass candidates do not prove actual sample delivery. No build/test/CI or promotion.

## TUI SDR Directory consolidation (SOURCE IMPLEMENTED / VERIFY)

- D14/PB-10: `rustyrig-client/v1.2.1-pre` `1f218856` ports local-default/proxy connection toggle (P), filtered random accessible disconnected receiver (X), and mark-health dialog (M) to the tree workspace; preserves favorites, manual add, source chooser, cluster inventory and explicit native accessibility checks. `79a87f5c` attaches directory at startup without explicitly focusing it; `b37149ca` removes duplicate legacy main.c form, polling and shutdown paths; `5d3b5b27` routes Alt+Z through the shared show event even if tab absent. Existing script layout retained on disk; no duplicate runtime form. Verify local bridge connect/disconnect, selected native proxy, random filter eligibility, marks, startup focus, directory commands, selection and shutdown. GTK hierarchy and remote trunk PCM work remain open. No builds/tests/CI or promotion.

## 2027-01-01 Explorer connection lifecycle and GTK owner identity (SOURCE IMPLEMENTED / VERIFY)

- D05/D06/D14/PB-10: `rustyrig-client/v1.2.1-pre` `6290718b` listens to existing per-profile connection-state events (authorized/disconnected/IRC disconnected/HTTP/auth error), invalidates pending and committed readiness immediately; retains cached rows and refreshes while either Explorer or newer SDR Directory is active. `cd2dd184` handles request-failed and inventory result errors, gates cached resource actions and rebuilds cluster rows. `25549836` separates actual GTK resource owner iterator from synthetic grouping iterator for inherited room identity and bounds FT-891 menu prefix indexing. Verify rapid reconnect, failed fetch, snapshot order, inherited room, GTK controls and newer directory. GTK full hierarchy flattening and legacy TUI SDR form consolidation still open; no remote trunk media or TX changes. No build/test/CI or promotion.

## TUI Resource Explorer and directory freshness (SOURCE IMPLEMENTED / VERIFY)

- D05/D06/D14/PB-10: `rustyrig-client/v1.2.1-pre` `f1ae40db` flattens TUI resource hierarchy to profile -> resource, retaining UUID keys and parent name context, uses authoritative offline/known-online metadata and transport state, labels retained inventory cached, disables operations on cached inventory, invalidates snapshot on observed disconnect and excludes it from cluster SDR rows. Preserve Explorer and SDR row selection by stable ID across projection. `b4aa4360` focuses newer directory workspace before refresh and shows loading/error/empty/filter-empty states. Verify reconnect, push inventory, selection and both directory entry paths. GTK hierarchy and immediate disconnect event/correlation hardening still open; one-second TUI state polling cannot prove every short reconnect observed; legacy main.c form remains. D01-D04 and independent trunk media lanes unchanged. No build/test/CI or main promotion.

## TUI read-only Admin workspace (SOURCE IMPLEMENTED / VERIFY)

- PB-10 / F11: `rustyrig-client/v1.2.1-pre` `bd834f55`, `6232ff07`, `e0a413b5`, `2e533a16`, `eab2282f`: dedicated Admin tab via bare `/admin`; six direct connected server tables (users, rooms, sessions, quotas, audit, PTT), one outstanding request pinned to profile/table, begin/row/end handling, numeric pagination, bounded UTF-8 field display, vertical/horizontal/page scrolling, timeout status. Uses existing native talk.admin transport and server ACL; no mutation, mesh relay targeting or generic admin event exposure. Existing explicit /admin commands unchanged. Existing reply protocol has no per-request ID; avoid concurrent same-table slash requests and verify timeout/reconnect behavior. Verify table results, unauthorized and IRC profiles, older pages, selected server changes and narrow terminals. Server-side generic errors may appear in Status rather than panel; full edit/action parity and mesh owner routing remain open. No build/test/CI or promotion.

## TUI routing selection and exit confirmation (SOURCE IMPLEMENTED / VERIFY)

- PB-10 / UI-02: `rustyrig-client/v1.2.1-pre` `3df92359` retains selected routing-list block by stable ID across live snapshot/PCM telemetry list rebuilds. `138a9ea6`, `06c907f8`, `a8c9d1d7`, `cb82d6ca` reuse existing Ctrl+C exit-confirm modal for unforced `/quit`, copy reason for asynchronous dialog lifetime, submit normal server quit only after confirmation, preserve forced quit. Remove NYI immediate-exit stub. Verify cancel/confirm/force, custom reason, active telemetry selection and window navigation. No build/test/CI or promotion. Remote Admin and Remote Trunk PCM execution remain open.

## Satellite track count and world wrapping (SOURCE FIX / VERIFY)

- User reports three current ISS tracks. `rustyrig-client/v1.2.1-pre` `4052b0b3` replaces three solid and three dashed orbital periods with one centered current orbit (-0.5P..+0.5P) and one subsequent dashed orbit (+0.5P..+1.5P) for fast-orbit satellites; samples exact endpoints, renders satellite layer once rather than inside base-world tile loop, unwraps horizon ring. `538a84f5` normalizes live ISS fallback marker and unwraps fallback horizon ring. Receiver-specific AOS/LOS prediction unchanged; slow-orbit track behavior retained. Verify ISS tracks, seam/pan/zoom, ring, fallback and other visible satellites. No build/CI or promotion.

## Map layer drag-and-drop (SOURCE FIX / VERIFY)

- User confirms Layers sidebar allocation improved but reorder drag failed. `rustyrig-client/v1.2.1-pre` `97a0b64a` gives each layer row an event-box drop target, adds a larger explicit drag grip with motion/button events and grip-to-grip drop support; inserts before/after target by pointer half and stable layer IDs. Same-section reorder retains enabled state, opacity and refresh; cross-section semantics unchanged. `0f0f1b2f` adds Move up/down to layer context menu as an alternative, sharing the reorder helper. Existing map_layers_apply persists and redraws the stack. Verify drag over checkbox/row/grip, both directions, hidden section and restart. Root cause inferred from source, runtime unverified; no build/CI or promotion.

## Patchbay watcher ownership and discovery diagnostics (SOURCE IMPLEMENTED / VERIFY)

- `librustyrig-patchbay/v1.2.1-pre` `bc001b4a`: retain creating thread-default GLib context and explicitly attach/destroy debounce GSource there; previously g_timeout_add targeted global default despite owner-context contract. `701c8a63` watch regression uses private context (including timeout) and asserts callback ownership. `ca567c85` includes module directory and registered/rejected counts in native PCM engine failure warning and per-file rejection detail at GLib debug level. No execution/ABI or PTT policy changes. Audit checked core scan/watch, shared discovery and client utility/logic consumers; org code search returned no hits and cannot prove full cross-repo coverage. Verify private-context watch, full directory scan, package upgrade and invalid module rejection. Engine selection still pinned for process lifetime, including failed first discovery; restart after restoring missing engine. No build/tests/CI run or main promotion.

## Patchbay 14-digit generation discovery regression (SOURCE FIX / VERIFY)

- User Debian librustyrig `test-audio-fanout` failed because rrpb-core registry silently filtered all new 14-digit module filenames. `librustyrig-patchbay/v1.2.1-pre` `ff1bd908` accepts both 10 and 14 digit generation suffixes, retains absolute directory/no symlink/regular file and descriptor ABI checks. `70f47b64` updates header docs; `10e94782` fixes expected full scan module count (12 families plus engine); `fffb4bfc` uses actual new filename for live reload fixture. Existing watch test exercises legacy width. Rebuild/install patchbay core before retrying librustyrig; restarting consumers required for pinned engine selection. No assistant build/CI/tests run. Verify clean module scan, engine and watched reload.

## Missing native providers and saved utility restoration (SOURCE IMPLEMENTED / VERIFY)

- REL-02/03, PB-10: `rustyrig-client/v1.2.1-pre` `1fe4ef6c`, `571293c4`, `0ebed414` share canonical provider type IDs and distinguish a registered failed native utility from normal disconnected SDR/room endpoints; GTK offers safe rescan for live failed instances without recreating them. Missing face styling, tooltip and normal properties remain. `0e7d6a44` TUI inspector/list show the missing provider ID, lowercase u requests existing safe rescan path.
- `4e26f0bb`, `36eec668` share startup's persisted utility replay for Restore Block on vacant slots instead of guessing type/rate from visual snapshots. Core owns replay with temporary TX inhibit, refuses if TX in progress, never overwrites an active slot. Existing saved routing, properties, clock and bindings are replayed via existing validation, not a guarantee each attachment succeeds. `38facb86` logs manual scan counts even without a successful swap, guards empty provider lookup and clarifies partial recovery status. Verify remove/install module with live graph, initial missing versus failed activation, incompatible ABI, saved AUTO and mixed signal wiring, same slot recovery and TX busy/deferred reload. No builds/CI/tests or promotion; full transactional hot handoff/rollback and server-side parity remain open.

## PCM accounting and CV SELECT refresh (SOURCE IMPLEMENTED / VERIFY)

- PB-09/F08: `rustyrig-client/v1.2.1-pre` `acda25c7`, `c413cd04`: independent LQ/HQ room TX graph metadata reads actual input mixer observation (input frames, queue range, drops/starvation); never invents a graph PCM output for the encoder. PTT/grant and codec paths unchanged. `ee1c77ad`, `468d2d02`, `5dcf81cc` expose utility mixer observations from the core (mixers, resamplers, listeners, input selectors/switches) without borrowing engine pointers or replacing actual published output counts with mixer-produced counts. Counts from engine observations can reset when engines are recreated and sum per-input accepted frames; do not infer end-to-end loss by subtraction.
- `b9d1845e` registers known zero for AF, recorder and non-mixer inline PCM consumer input accounting at successful creation; excludes RF/VFO, free-running generators. `8251f7d4` shows unknown rate/queue/drop/starvation as dash in TUI rather than misleading zero. `8c5adaea` prevents CV SELECT model rebuilding while its popup is shown and guards null selector focus checks. Existing voltage mapping preserved. No build/test/CI run; verify counters against actual feeds, reset behavior, LQ/HQ independence, GTK/TUI display and CV SELECT open during graph refresh. Missing-module recovery and complete instrumentation remain open.

## TUI recovery and patchbay telemetry (SOURCE IMPLEMENTED / VERIFY)

- PB-10 / F09 / F11: `rustyrig-client/v1.2.1-pre` `2373049f` resolves registered TUI conversation owners without stale cptr fallback; local SDR remains special, workspace and server-status views cannot become chat targets. `aeff529c` enables existing Config and log workspace navigation and validates /win input. `2a8c4a5a` resolves friendly room and owner state in top line, avoids IRC VFO display. Existing empty prompt callback already produces `> ` with renderer; duplicate status rows still require live inspection. `eb90b13e` pins plain chat sends to the authenticated connection.
- PB-09 / F08: `9b3574f3` exposes existing snapshot PCM input/output frame counts (including zero, unknown as dash), sample rate, queue ms, dropped frames and starvation events in TUI graph inspector and list. This is presentation of existing telemetry, not universal new instrumentation. Remaining: identify uninstrumented nodes, CV SELECT widgets and module recovery, TUI Admin and remote graph parity. Verify mixed IRC/native tabs, offline owner, server notice, Config/log navigation, local SDR, compact terminal dimensions, counters vs GTK. No assistant build/tests/CI or promotion.

## 2026-12-31 Patchbay build generation overflow (SOURCE FIX / VERIFY)

- User build reached +r100 and Debian packaging rejected revisions >99. `librustyrig-patchbay/v1.2.1-pre` `683b85b2`, `1ae73565`, `4f2949e4`, `b6206bee` expand generation suffix to six fixed digits (1–999999), including standalone default/docs. Loader uses numeric uint64_t generations; Debian install wildcard unaffected. Verify next package build, install and live module reload. Existing same-date revision reuse remains disallowed by allocation policy. No builds or CI run.

## 2026-12-31 IRC WHOIS transport leak (SOURCE FIX / VERIFY)

- EFnet returned 421 for native `talk.whois` JSON targeting `irc.deft.com`. `rustyrig-client/v1.2.1-pre` `08dfc9dc`: send IRC WHOIS via `irc_send` and retain pending-reply routing; skip automatic WHOIS on dotted server hostname tabs. Native requests remain on the existing native transport. Verify explicit and automatic nickname WHOIS, notice tabs, simultaneous native/IRC connections and failed-send cleanup. No builds/tests/CI run. The appended PRIVMSG text in the reported error has not been independently traced.

- Follow-up transport audit: `022bd4a5` adds fail-closed `dest->is_ws` guard to client `ws_send_dict` before wire encoding (both IRC and native use the native transport interface). `c6c7dfb3` rejects native destinations in `irc_send`. `1746d8eb` pins chat commands to validated connection and blocks IRC /room. `5de59bf5` guards QRZ server fallback, `c837142c` guards remote VFO selection, `c76f90e5` includes IRC declaration for WHOIS. `abfd9d3c` fixes legacy socket sendq flushing after short writes (including a trailing LF). **VERIFY:** mixed IRC/native connections, IRC WHOIS/PRIVMSG/NOTICE/JOIN/PART/LIST/TOPIC, rejected native actions, native chat and reconnect, partial socket writes. The exact concatenated PRIVMSG report was not reproduced; no build/CI/tests run. Keep on preview.

## 2026-12-31 AF cursor readout, classic Panels menu and Layers usability (SOURCE FIX / VERIFY)

- `rustyrig-client/v1.2.1-pre` `2c1c9466`: wire AF pointer motion, leave and release on both the Cairo drawing and optional GL area, not just the enclosing event box. Keep the existing frequency transform and fullscreen mapping; ignore parent-to-child crossing as a leave.
- `5144698c`, `14d13fca0`: `ui.new-panel-menu` boolean defaults false; restore native four-square menu, keep the experimental expander popover opt-in, share current callbacks and preserve originating page for visibility actions and the bulk chooser.
- `85d26e2a`: map Layers sidebar puts per-layer settings and source status in collapsed Options, wraps toggle names and respects explicit hide across show-all. Reset stale SatNOGS status widget pointer on rebuilding. User complaint did not identify a precise Layers failure, so these are usability changes rather than a confirmed runtime diagnosis.
- Follow-up: user clarified only one layer row was visible. `31e9fd31` explicitly expands the sidebar content and scrolled list vertically, reserves 120px minimum list content height, and collapses global display sliders. Suspected allocation issue; verify actual visible row count and scrolling at normal and reduced window heights.
- **VERIFY:** user build/GTK smoke test; AF hover/drag and leave on Cairo, GL and fullscreen, both menu modes and bulk visibility, map layer checkboxes, Options, search, drag order and hide/show. No assistant builds, tests or CI; no promotion to main.

## 2026-12-31 per-view AF/RF waterfall exaggeration (IMPLEMENTED / VERIFY)
- Tester reported Exaggeration slider could not move. Initial GtkScale was embedded directly inside GtkMenuItem; GtkMenuShell consumes input grabs. `rustyrig-client/v1.2.1-pre` `5ac74b8c`, `47b49f1f`: replace with normal Exaggeration… menu action; open native GTK slider dialog from a deferred idle callback *after* menu releases grab, preserve 1–5× live redraw/save for AF/RF. `45b3a5a0`: update source regression checks. **Await user smoke test**, no assistant builds/CI.


- `rustyrig-client/v1.2.1-pre` `0bbb6aef`: AF and RF waterfall right-click menus now include a live Exaggeration slider (1.0–5.0×, 0.1 increments, default 1.0). Independent SQLite settings per viewer/member; stable panel member rebind reloads its own preference. Fullscreen and docked drawings redraw together.
- Display-only contrast function `clamp(0.20+(normalized-0.20)*factor,0,1)` leaves FFT/PCM, source frequency and gain unchanged. Applied consistently to AF 2D trace, AF 2D mono/stereo pixel raster, RF 2D waterfall raster, AF/RF Cairo 3D ridge height/palette and AF/RF OpenGL 3D sampler. Existing 3D Peak Height remains a separate geometric setting.
- `eb466bd7` adds source-contract regression checks for the control, persistence and rendering paths. **No build or tests run by assistant**; user verification needed on AF/RF 2D, Cairo 3D, OpenGL 3D, multiple independent views, dragging scale inside GTK menus, fullscreen, switching tabs/restart and neutral 1.0× baseline. Keep out of `main` until tested.

## 2026-12-31 / 2027-01-01 AF Waterfall AUTO native-clock and lane readiness (INVESTIGATE / SOURCE FIX / VERIFY)

- Tester continues to reproduce blank AF waterfall with rate=Auto while setting fixed 48 kHz works. Traced `audio_pcm_publish_subscribers` → `rr_audio_utility_feed_format_collect` → `util_feed_af` → `rr_af_spectrum_push_rate` → `rr_af_spectrum_read_rate`.
- `rustyrig-client/v1.2.1-pre` `d277f0f7` adds CAS selection for each lane, retaining higher observed rate until it has stopped for >3s. **Correction:** even before this patch, the sole `util_feed_af` caller held the shared recursive PCM source-epoch mutex; separate producer threads cannot interleave these operations in the inspected path. CAS is not evidence of the reported blank-AUTO cause. Serial event ordering, binding, FFT accumulation, and presentation remain to be isolated. The prior string-based regression `6808fa7c` does not test PCM arriving at the FFT.
- `d277f0f7` also explicitly restores saved AF `rate=auto`; `7773ca75` stops reporting the internal 16-kHz startup placeholder as the graph sink clock. `dbf75f3f` fixes a distinct reader defect: the graph viewer previously required a wired, ready left input before looking at the right. It now observes both independently, displays a healthy single lane in mono and combines FFT bins only when both clocks agree; it does not add SRC or change any wiring. Readiness diagnostics under `audio.af` are DEBUG, throttled, and include both binding IDs, last observed rates and readiness; idle/squelched PCM is not automatically a warning. This is a source fix, not proof it explains the reported Auto symptom.
- `dbf75f3f` registers `rrclient/tests/test_spectrum_af.sh` for actual asynchronous FFT and graph-lane readiness (same-rate stereo, right-only, unavailable left, mixed clocks, recovery); bounded retries tolerate visualization trylock misses. No assistant build or test execution.
- **VERIFY together on the next user-led preview build:** record client commit, compare fixed 48k and Auto with the same wired RX source and no rewiring. Enable only `audio.graph.rate:info,audio.af:debug` for the reproduction, then restore Normal. If Auto never selects a clock, inspect exact source binding and accepted PCM. If selection succeeds but neither FFT is ready, inspect accumulation/freshness; if FFT is ready yet blank, trace renderer delivery. Check native and 16k compatibility packets, 44.1k, persisted AUTO, right-only and stereo. Use the same build for hover on Cairo/GL/fullscreen, Exaggeration slider drag and Layers/Panel menu checks. No CI or main promotion pending user verification.

## 2026-12-31 GTK chat viewport and SDR directory performance (SOURCE FIX / VERIFY)

- Tester log, 17:02–17:10: MAIN chat notebook retained a 368px page/composer allocation after a dock compressed the scrolled viewport from 365 to 228px. `rustyrig-client/v1.2.1-pre` `f71b7382` now enables an outer vertical scroll only if the mapped chat composer is actually below its viewport after allocation, then requests notebook/viewport resize and reuses the existing scroll-to-composer path. Ordinarily the transcript alone owns scrolling.
- SDR directory emitted 1155/441/385ms full tree rebuild warnings for 3712 receivers. `ab74bf1a`, `455ad91f` temporarily detach the sorted TreeView model during a structural tree-store rebuild to avoid GTK processing each row's insertion as a visible sort/layout update. The sorted model stays referenced while detached and is reattached before expansion, selection and viewport restoration.
- Audio diagnostics: local SDR bridge reported native 24kHz input and about 48kHz output, accepted=100%, rejected=0. Raw media IPC and resampler output both show 100–140ms gaps, later one roughly 527ms gap; auto-notch processing peaks below 3ms. Treat this as source/IPC scheduling or upstream delivery investigation rather than evidence of a heavy DSP callback. Current build also had no server profiles connected.
- **VERIFY:** user build/GTK smoke test: squeeze MAIN with dock open/closed, ensure chat editor remains visible and transcript can scroll to its last line without nested-scroll traps; SDR directory expansion, favorites selection, sorted/filter state and scroll positions across repeat refreshes; compare rebuild durations and audio ingress gap counters. No builds/tests/CI run by assistant; keep on preview until validated.

## 2026-12-31 routing overlap deconfliction and AF UI rate contract (SOURCE FIX / VERIFY)

- `librustyaxe/v1.2.1-pre` `da642bc8`, `925d6c6a`: shared GTK patchbay painter adds a view-only bounded post-router pass to detect coincident orthogonal runs and attempt 16px offset jogs; same-source/same-target same-state electrical stems remain intentionally shared. This must not change graph socket IDs, runtime edges, or user-placed block positions.
- `db7a8e66`: correct jog entry/exit placement: the initial +/-12px overlap padding itself triggered the >=12px overlap test, so otherwise-valid detours were discarded. Retain at most 8px terminal leads; use +/-2px overrun around coincident stretches. `f215e4ac` adds source-level C regression scenarios for long shared vertical alleys, blocked jog candidates, and exact endpoint preservation.
- `rustyrig-client/v1.2.1-pre` `7b50e833`: graph-owned AF waterfall tooltip no longer tells users to wire only 16 kHz mono; documents L/R graph inputs, native-rate AUTO (16/44.1/48 kHz), and fixed-rate matching policy.
- **VERIFY:** user build/runtime required. At normal and HiDPI scales, inspect inactive/active and separately colored live wires sharing long corridors, reverse-facing fanouts, and actual splice ownership. Ensure no new block crossings, no alternate-color flicker, no CPU regression on large graphs, and picking follows displayed wire paths. AF AUTO remains an **open runtime bug** (manual 48 kHz works); tooltip correction is not a claimed functional fix. No assistant builds or CI; do not promote to `main` until tested.

## 2026-12-31 structured patchbay module logging (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `75215c51`: logic module startup, activation,
  generation swaps, scan completion, and failures now use the structured
  logger under `module.logic` (`LOG_INFO` for successful lifecycle/reload
  events; `LOG_WARN` for rejected, missing, or failed providers).
- `rustyrig-client/v1.2.1-pre` `e732f2c1`: all 11 native patchbay processor,
  meter, generator, multiport, watcher, handoff, and activation log calls
  move from `audio.plugins` to `module.patchbay`, preserving severity.
  The user-visible GLib `g_message()`/`g_warning()` reload lines are gone.
- Checklist update: `rustyrig-client` `bf759041`.
- **VERIFY:** confirm reload messages appear in the normal logger and can
  be filtered independently with `module.logic` and `module.patchbay`.
  No builds/tests/CI run.

## 2026-12-31 reverse-facing fan-out and panel stacking menu cleanup (IMPLEMENTED / VERIFY)

- `librustyaxe/v1.2.1-pre` `368f4a6d`: reverse-facing fan-out bundles now
  invoke the bounded obstacle maze even when the fallback U-route is clear;
  the renderer keeps the shorter clear result. This specifically targets
  filter-to-waterfall layouts where facing sockets point away from each other
  and a narrow gap between block faces can serve as a much shorter aisle.
  Renderer test `c24dd800` + `f292f2c5` exercises two branches and asserts
  that the path uses the inter-block aisle and beats the full perimeter detour.
- `rustyrig-client/v1.2.1-pre` `0cca301f`: remove the duplicate standalone
  Bring to Front action from the panel settings menu; retain it under
  Stacking. The separate right-click chrome shortcut remains available.
- **VERIFY:** user build/manual check pending; no builds/tests/CI run. Inspect
  Low-pass Filter → AF Waterfall fan-out and other reverse-facing bundles,
  ensuring paths clear both block faces and remain readable at HiDPI.

## 2026-12-31 patchbay cable aisle length and fan-in junction placement (IMPLEMENTED / VERIFY)

- `librustyaxe/v1.2.1-pre` `9d62b266`: obstacle-aware orthogonal routing now
  evaluates the initially clear route against alternate clear corridors and
  chooses the shortest, rather than accepting an unnecessarily long
  bottom-of-block detour. `b24814c6` adds a headless regression case.
- Fan-in groups now place their shared splice farther upstream, scaling
  with producer count and clamping to available horizontal clearance
  (`b671dbc9`). The source stem is clamped ahead of the splice so a large
  lane offset cannot reverse the route (`373a3076`). Renderer regression
  cases cover two- and three-producer groups (`21c89cf5`).
- `librustyrig-client/v1.2.1-pre` `b2b9b833`: selected-block Pack actions
  leave 56 graph units between blocks for cable aisles; `librustyaxe`
  `810d20a1` clarifies the menu labels.
- **VERIFY:** tester should confirm the new shortest aisle is still clear
  of every block, shared fan-in paths branch earlier without pin crossings,
  and packed layouts leave adequate room at normal/HiDPI zoom. Manual node
  positions are not silently changed during redraw. No builds/tests/CI run;
  keep changes on v1.2.1-pre until tester validation.

## 2026-12-31 patchbay parallel virtual-outlet cable overlap (IMPLEMENTED / VERIFY)

- Reproduced from the user's Output Switch -> Trunk A screenshot: numbered
  switch outlets are separate graph nodes painted over one parent face, so
  the shared renderer treated them as unrelated sources and reused the same
  cable aisle. Translating all blocks cannot correct that relative routing.
- librustyaxe/v1.2.1-pre: renderer node route-group metadata
  e511999d; sibling virtual-source lane allocation and stable socket
  ordering b4705532; clearer 18px aisle separation a3c358f9.
  Regression coverage in test_fanin_route.c: 0b474339, strengthened to
  require visible aisle clearance in d2c30710.
- rustyrig-client/v1.2.1-pre 2524adbd assigns N1..N8 the parent switch
  route group. FEATURE-RECOVERY-CHECKLIST.md updated (39d4e8c1).
- VERIFY: user build/runtime should confirm two switch outlets feeding
  Trunk A render as distinct cables at normal/HiDPI zoom and remain separately
  selectable. No builds, tests or CI run by assistant; do not promote to
  main until tester validation.

## 2026-12-30 whole-preview promotion to main (DONE: Git merges; runtime verify separately)

- **User confirmation:** local integrated build succeeds; explicitly requested promoting *all* available `v1.2.1-pre` changes rather than only the Place Marker patch. No assistant-initiated CI/build/tests.
- **Merged:** `rustyrig-client` [PR #128](https://github.com/PripyatAutomations/rustyrig-client/pull/128) merge `f2718530`; `librustyrig` [PR #29](https://github.com/PripyatAutomations/librustyrig/pull/29) merge `9a7bd002`; `librustyrig-patchbay` [PR #1](https://github.com/PripyatAutomations/librustyrig-patchbay/pull/1) merge `c23f5203`; `librustyaxe` [PR #37](https://github.com/PripyatAutomations/librustyaxe/pull/37) merge `2cc6962c`; `rustyrig-rrserver` [PR #31](https://github.com/PripyatAutomations/rustyrig-rrserver/pull/31) merge `4526a62d`; `rustyrig-rrbridge` [PR #10](https://github.com/PripyatAutomations/rustyrig-rrbridge/pull/10) merge `79218a6d`; `rustyrig-modems` [PR #11](https://github.com/PripyatAutomations/rustyrig-modems/pull/11) merge `f36a44f6`.
- All seven GitHub comparisons showed main as an ancestor of `v1.2.1-pre` (no divergent main-only commits), so full PR merge was straightforward. **Exception:** repository path `PripyatAutomations/rustyrig-fwdsp` returned GitHub 404 and could not be inspected/promoted; verify its canonical repo name separately. Do not claim it was merged.
- This milestone is a **branch promotion**, not blanket functional completion: keep per-feature `IMPLEMENTED / VERIFY` until user testing, and continue using safe PTT/graph reload gates.

## December 30 map watched-decode visibility (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `3d4e8ade`: map spot rendering now uses two passes through the same SQLite statement, placing own-call/watchlist markers and collision-aware labels before ordinary decodes. This prevents high-volume ordinary traffic from consuming the label budget first. Existing age, layer, mode-symbol, clipping and collision rules remain in effect.
- `28ad8a0e`: recent-decode sidebar also uses high-contrast filled amber/yellow backgrounds with dark bold text for watched/own-call rows, matching map marker semantics.
- Earlier related decoder alerts: `dddbcfd0` distinguishes CQ using own callsign, directed calls with a plausible caller, and plain own-call mentions; treats possible self-spots neutrally rather than claiming impersonation. Only local PTT recency is known; cross-radio TX provenance still remains open.
- **VERIFY (user build/runtime):** dense FT8 map with many more ordinary spots than watched spots, overlapping watched labels, label budget/age/zoom, APRS layer, CQ filters, and light/dark GTK decode sidebar. No build/test/CI run. Do not promote to `main` before tester validation.

## December 30 Layers sidebar mouse-wheel safety (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `7376bac2`: wheel input over map Layers sidebar opacity, line thickness, marker-scale sliders and refresh-minute spin buttons now scrolls the layer list rather than changing a setting under the pointer. Slider dragging and explicit numeric editing remain functional.
- Addresses tester report (luldangs, 10:58): scrolling the settings list accidentally changed horizontal sliders under the cursor. This is deliberately stricter than restricting slider changes to direct hover: even direct hover does not change values with the wheel.
- **VERIFY:** wheel/trackpad over opacity sliders, top settings sliders, refresh spin controls, and whitespace; scroll list should move but values remain unchanged. Also verify drag/keyboard adjustments and HiDPI. User handles builds; no CI/build/tests run and `main` unchanged.

## December 30 QRZ credentials and map callbook hover (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre`: `a104e73d`, `e7cad97a` integrate the existing API Keys dialog's `qrz.xml.username`/`qrz.xml.password` with `/call`/`/qrz`; the canonical `/etc/rustyrig/callsign-lookup.cfg` remains the helper endpoint/cache configuration. Local user credentials are passed to the native helper using a private temporary config, never sent to an rrserver. Existing shared system config also remains usable; connected rrserver fallback is retained.
- `cf656faa`, `cb8e866e`, `cf93ad71`: QRZ command availability and context-menu lookup for saved markers, decoded station spots, and POTA callsigns. A disconnected client without a configured local helper/credential path disables the action.
- `de3fa0a4`, `526dd11a`, `b7a3f6be`, `b75b61e8`: bounded client-session cache populated by received lookup result lines (local helper and rrserver), with public station fields only. Saved, decoded and POTA marker hover tooltips append cached information without network I/O or helper execution. The helper's existing disk cache is separate; this new tooltip cache does **not** reload historical cache records after restart.
- **VERIFY:** API Keys dialog credentials, offline local lookup, server fallback with no local key, disabled action when neither path is available, actual QRZ helper output labels, map hover before/after lookup, and cache behavior after client restart. Native helper must be installed and configured. No build/CI/test run; `main` remains the tested baseline.

## December 30 receiver-relative marker details (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `8fcf6247`, `4d5219b9`, `a6737e25`, `6bd468e9`, `2fe548e5`: map hovers and marker context **Details…** use one great-circle distance/initial-bearing formatter based on the map's already-validated live rig/SDR receiver locations, consistent with the geodesic path overlay and existing preferred distance units (miles/km with the alternative in parentheses).
- Coverage in this pass: saved markers, decoded callsign spots, POTA activators, active/directory receivers, METAR and weather icons, sea-temperature stations, USGS earthquakes, and NASA event markers. The distance formatter names its reference receiver; if spot metadata resolves an unambiguous receiving graph source, only that receiver is shown. Otherwise multiple known receivers may be shown explicitly rather than inventing a source. If none has a location, show unavailable.
- **VERIFY:** GTK hover/click marker hit testing, source-specific decoded spot Details, multiple receivers with independent grid locations, all provider marker families, antimeridian and near-polar bearings, unit preferences and dark/light UI. This is a source-level implementation, **not** a completed runtime audit of every future or dynamically added marker type. No builds/tests/CI run, `main` untouched.

## December 30 builtin map marker Details parity (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `5c8c11ed`: satellite OMM/SGP4 point markers (selected and visible catalog subset), ISS telemetry fallback, solar/antisolar subpoints and station antipode now use shared hit-testing for tooltip and right-click **Details…**. Calculated receiver distance is to the satellite's ground position, not slant range.
- `717ae5a5`: connected graph/rig receiver markers without an SDR directory entry now offer right-click **Details…** based on the same active receiver snapshot already shown on hover.
- `105a70dc`: consistent cached callbook information in saved/decoded/POTA Details dialogs as well as hover, with no network request from hover/Details. `36c0ac50`: opacity-zero/nonrendered reference markers are not interactive.
- **Point-marker audit:** decoded/APRS, saved/user markers, connected rigs/SDRs, SDR directory, METAR/weather, sea stations, earthquakes, POTA, NASA EONET, satellite/ISS, solar noon/midnight and antipode now have receiving-location distance/bearing on hover and right-click Details. Raster/area overlays (NEXRAD, GOES, grayline, weather fields, auroral area, etc.) and measurement/path annotations are *not* point markers; they retain their separate interaction model.
- **VERIFY:** live GTK hit testing, multiple receiver origins, receiver directory overlap, dragged pan/zoom and date line, selected/nonselected satellites (above-horizon filters), satellite ground-track labeling, hidden/zero-opacity layers, cached callbook details and HiDPI. No build/tests/CI run by assistant. Promote to `main` only after user runtime validation.

## December 30 control widget Titles and UI Properties (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `c6fc6d43`: compact controls (numeric sliders/knobs/selectors/CV selectors and toggle switches) have a separately persisted user-editable **Title** property in the provider-backed Properties editor. The visible floating-panel titlebar shows it; old widgets default their title from their existing label. Their graph identity remains `control.<UUID>` and is not renamed when Title changes. Removed the redundant in-widget clickable label/drag strip; normal floating-panel chrome provides the drag handle and its settings/Properties access.
- `fbb8e0a1`: right-click **Properties** on control faces in UI view stays enabled even with disconnected bindings; graph `control.<UUID>` resolves to the existing control property editor instead of accidentally creating another numeric widget. `ccc6f7f9`: Properties shows read-only **Internal name** (`control.<UUID>`) for both switches and other compact controls.
- **VERIFY:** edits and restart persistence (including old saved widgets), switching between UI/routing, right-click on title and interactive knob/toggle/selector faces, disconnected target behavior, graph UUID source wiring, long Unicode titles/HiDPI, panel docking and roll-up, and menu/drag interactions. No builds/tests/CI by assistant; keep `main` as validated baseline.

## December 31 AF AUTO PCM clock + short-source fanout splice (IMPLEMENTED / VERIFY)

- **AF AUTO remains blank while fixed 48 kHz works (tester repro, local.sdr.A → proc.utility.4):** `rustyrig-client/v1.2.1-pre` `b9c7cb21`, `7775c092`, `33d48a4b` replace a stream-registry-only packet rejection that could discard actual native 48 kHz frames whenever registry metadata identified a different (compatibility) clock. AF Auto now selects live packet clock independently per L/R input, prefers the highest concurrently observed rate, and accepts lower packets after >3s of higher-rate silence. Source changes and rate option changes clear the selected clock. No implicit resampling; fixed-rate policy remains matching-only. `15f6e7a5` adds an opt-in source contract. **User compile and actual AF FFT test pending.**
- **Local SDR / AF / Output Switch shared splice:** `librustyaxe/v1.2.1-pre` `dbf7245f`, `4aad3e18` make same-source fanout with a short nearby AF destination use a common 16px stem as distant same-output consumers, subject to obstacle-clearance check. This aims to place the visual split at the shared vertical trunk turn below the waterfall, rather than immediately on the SDR output. **Visual test pending**; no change to persisted graph cables, socket IDs or executable DSP.
- No builds/CI run; no promotion to `main`.

## December 31 object descriptor wire serialization login loop (SOURCE FIX / VERIFY)

- Tester server logs show `Invalid outgoing field protocol.profile for object.descriptor` followed by `Aborting catalog snapshot initial-objects`, wire-send failures, disconnect and repeated login. Cause: `rrserver/relay.catalog.c` puts `protocol.profile` in signed server-to-server node catalog descriptors but client-facing cloned relayed `object.descriptor` frames omit stripping this server-only field; strict `librrprotocol` outgoing schema rejects it. `rustyrig-rrserver/v1.2.1-pre` `838a545f` adds `protocol.profile` to the existing `rr_relay_strip_catalog_identity` filter; the original internal signed mesh descriptor stays unchanged. Regression guard `de5cf7f9` (not run). Verify login + initial object snapshots on a relayed multi-server setup, especially nycvny37 link. Do not mask serialization errors or relax wire schema. No builds/CI run.

## December 31 repeated librustyaxe rebuild on GTK-only changes (SOURCE FIX / VERIFY)

- `rrpk/master` `159a86d2`: removed global hash of `rrpk_compile_module` from every package's cache recipe; replaced it with an explicit generic recipe-contract ID and client-only libnotify build key. Client GTK flag changes cannot invalidate an unchanged `librustyaxe` package.
- `2b6a58b2` / `b9526245`: migrate legacy whole-function recipe hashes for unchanged shared SDK packages, with verified artifact checksums/installed versions and all-dependencies-cached guard to avoid a one-time cascade of unnecessary rebuilds. Genuine source/ABI/toolchain/profile changes or pending rebuilds still miss and rebuild.
- `106f8807` documents behavior; `19079152` adds source and fixture regression check (not run). **Tester verify:** after updating rrpk, `./toolkit build --package rustyrig-client` should show `[CACHED]` for unchanged `librustyaxe` / other SDKs and build only client; if `[MISS]` remains, capture the reason, particularly `source`, `explicit rebuild pending`, `untracked build input` or installed-version mismatch. No build/CI run.

## December 31 OpenGL waterfall diagnostics and retry (SOURCE FIX / VERIFY)

- `rustyrig-client/v1.2.1-pre` adds Debug > OpenGL > Re-Initialize OpenGL and OpenGL Stats (Log tab), with a standalone fallback OpenGL toolbar menu for non-extensible Debug widgets. The Stats menu also opens an unfiltered dialog (INFO-level Log output alone is hidden under the Normal profile). `gtk.waterfall.debug` records compile flag support, RR_WATERFALL_SOFTWARE override, per-view GL context errors, renderer string, initialize attempts, ready/failed state and frames drawn. Reinitialize releases GPU resources, re-creates available GtkGLArea contexts, clears transient retry state and queues rendering without resetting FFT history. `rrclient/tests/test_waterfall_opengl_debug.py` source guard added, not executed. Verify menu visibility, log output, GL retry on desktop, and software fallback; no builds/CI run.
- Build guidance: `USE_OPENGL ?= true`; non-Windows and `pkg-config --exists epoxy` are needed for `-DRR_WATERFALL_GPU_GL=1`. `RR_WATERFALL_SOFTWARE=1` forces Cairo at runtime. A compiled GPU renderer can still be rejected for llvmpipe/swrast/software or GL 3.2 context failure.

## December 31 waterfall origins and SDR directory page stability (SOURCE FIX / VERIFY)

- `rustyrig-client/v1.2.1-pre` `70e73171`: clarified `&local-sdr` tab lifecycle: generic `gtk_chat_room_remove` on bridge/room disconnect or cancellation leaves local SDR tab intact; only explicit chat tab close calls `gtk_chat_room_remove_internal(room,TRUE)` after its existing disconnect/part sequence. Source regression contract `cdeabca3`. Verify connect, cancel and disconnect retain `&local-sdr` until explicitly closed, then reopening works; no builds/CI run.


- `rustyrig-client/v1.2.1-pre` `9b4df4a3`, `cdef59e9`, `ac85416b`, `309c4520`: Independent per-view, per-mode four-way waterfall history origins (Top / Bottom / Left / Right). AF and RF 2D raster and Cairo 3D use the selected origin; OpenGL 3D receives the same logical horizontal/reverse time transform. Existing per-view horizontal flow settings seed initial origins. Saved separately per widget for 2D/3D, no FFT data resets. Source contract `93dee3a2`, docs `7bfadf98`. Tester verify origin/axis/hover correctness for all four directions and fullscreen, including GL fallback.
- `rustyrig-client/v1.2.1-pre` `c1856529` preserves active GtkNotebook page by widget when disconnect removes a room/chat tab (not numeric index); `1537c217` / `c3927b8a` ensure `&local-sdr` tab creation triggered from the selected SDR directory cannot steal the directory view. Source contract `29ff0351`. Tester verify right-click Disconnect, Cancel Connection, Cancel Connection Attempts, active connection teardown, and repeated connect/disconnect without switching tabs.
- Source changes committed; no builds/CI executed; awaiting tester verification before main promotion.

## December 31 SQL debug logging and 2D waterfall density (SOURCE FIX / VERIFY)

- Confirmed SQL statement tracing in `rustyrig-client/v1.2.1-pre` `rrclient/database.c` already emits `LOG_DEBUG` at `db.debug`, behind `debug.db.show-sql`; `rustyrig-rrserver/v1.2.1-pre` `rrserver/database.c` also already emits `LOG_DEBUG` at `db.debug`. The INFO `debug.db` flooding reported by tester matches older `main` source, not current preview. Preserve SQL execution failures and slow-operation alerts at operational warning/error levels (those aren't statement tracing). Guard commits: client `a269e066` and server `2d095d4c`. Do not promote to main until build verification.
- `rustyrig-client/v1.2.1-pre` `14dc6fce` / `148be51f` adds per-view persistent 2D History scale: accurate 2px/row (default), relaxed 4px/row, sparse 8px/row, or classic stretch (last 48 AF/32 RF rows). All modes retain full 1024-row history; 3D settings independent; both vertical and horizontal time flow use the scale. `598b22c2` source-contract guard; `f1a9d820` documentation. Tester check 4K large panels, resizing, fullscreen, per-view persistence, and RF marker alignment. No builds/CI run.

## December 31 GTK log level change stalls (SOURCE FIX / VERIFY)

- Tester observed temporary GTK freeze changing log verbosity. `rustyrig-client/v1.2.1-pre` `8f83307f` defers/coalesces log-level and search refilter requests (previously synchronous `gtk_tree_model_filter_refilter` over 3,000 retained rows inside the settings apply event); `0cca8f0a` replaces one GTK idle GSource per asynchronously queued log with a single queued idle draining at most 64 entries per iteration. Existing 2,048 pending-message cap, drop accounting and GTK owner-thread discipline remain. **Tester verify:** change info/debug/crazy, scroll and filter log rows while heavy messages arrive; ensure no freezes, missing rows or shutdown warnings. **No build/CI run.**

## December 31 incremental client rebuild refinement (IMPLEMENTED / VERIFY)

- `rrpk/master` `7a24f77b`: version/commit-aware rebuild state no longer `distclean`s all of `rustyrig-client` just because a header changed, provided every existing `build/rrclient/**/*.o` has a corresponding GCC `.d` dependency file. Changed source/header timestamps are refreshed after Git updates, and make recompiles only dependent objects. An absent/incomplete dependency inventory, changed Make recipes, rewritten history, deleted source or version change still requests a full clean. Other repositories retain the conservative policy.
- `rustyrig-client/v1.2.1-pre` `5ad6d7b8`: split GTK compile and link fingerprints; link-only flag/object-inventory changes now relink GTK without deleting ~100 GTK objects. `550d80c1` makes generated config headers order-only for compilation and linking: compiler `-MMD -MP` dependency files determine the actual affected translation units.
- `rrpk/master` `945617af` adds an opt-in source contract. **Verify:** after a known-good client build, edit a GTK-only `.c` then a waterfall-specific `.h`: expect one/few GTK compilations plus relink, with no unrelated application or library compilation. Compare with intentionally changed compiler flags (which must invalidate affected GTK objects).
- Build system signatures changed, so the first build with the new scheme may still rebuild GTK objects once. **Not run:** builds, CI or tests. Active source stays on preview, no `main` promotion. Larger future work: reduce recompilation from broad Makefile/ABI dependencies across repositories without losing correctness.

## December 31 OpenGL waterfall initialization gating regression (SOURCE FIX / VERIFY)

- Tester reports **Disable 3D when GPU unavailable** forces AF/RF back into 2D even on accelerated Mesa hardware. `rustyrig-client/v1.2.1-pre` `cfa16127` enables GTK GLArea auto render and initializes the shader/context before first FFT/radio data arrives. The old GL render callback returned early for `!count`, leaving `state->ready` false; the checkbox then treated a merely unprobed renderer as unavailable. The first hardware probe now refreshes the software overlay immediately. `d88190e3` prevents repeated fallback redraws on failed shader/context init. `a52b09ca` guards early init and auto-render in the opt-in source test.
- **Still needs user compile/runtime verification** of real `gtk.waterfall` GPU renderer line, AF/RF 3D availability and fallback, GTK GL-area compositing, and lack of redraw loops. Hardware acceleration cannot be inferred solely from checkbox behavior. No builds/CI or main promotion.

## December 31 AF/RF waterfall 3D renderer policy and sampling (IMPLEMENTED / VERIFY)

- **GPU/CPU visibility:** `rustyrig-client/v1.2.1-pre` `a4118bb6`, `82e76857`, `32cb3e40` report selected compiled/runtime OpenGL backend, actual GPU renderer, and Cairo fallback/context failures through `LOG_INFO`/`LOG_WARN` in the `gtk.waterfall` subsystem. OpenGL startup is provisional until the context is initialized.
- **Hardware-only 3D option:** Same source commits add the shared, persisted AF/RF menu checkbox "Disable 3D when GPU unavailable". Default remains OFF (software 3D allowed); ON preserves the stored mode while displaying 2D if OpenGL perspective rendering is inactive, including unsupported horizontal-flow 3D. Toggling immediately repaints all viewers.
- **GPU column sampling:** `46902902` samples FFT strength once per frequency column per ridge, reusing the next value for adjacent segment shading instead of duplicate calls. Existing 3D complexity budgets and resize-driven local history remain intact.
- **Open:** User-run compile and GTK runtime checks for GL/context fallback, hardware-only toggle in AF/RF and fullscreen, OpenGL/CPU log messages, quality controls and the existing waterfall resize/AUTO-rate regressions. No CI or local builds run. No main promotion.

## December 30 control widget Title regression hardening (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `f72fe241`: toggle-switch transactional Properties updates now prevalidate the new `title` field's length and newline restrictions before applying **any** field. Prevents partial mutation when Title is invalid and other switch properties are changed in the same dialog.
- `00361276`: new opt-in source-level regression guard `rrclient/tests/test_gtk_control_titles.py` covers distinct internal UUID and display title, persistence/restoration, regular panel header replacing the edit strip, provider-backed Title and read-only name descriptors, title prevalidation, and both UI and Routing Properties dispatch.
- **VERIFY:** manual GTK Title edit for switch and numeric control followed by reopen/restart; Properties in UI view when disconnected, right-click graph widget, panel docking/rollup and Unicode title; reject an overlong Title without applying accompanying switch edits. Test file has been added but **not executed**; no builds/CI. `main` untouched.

## December 30 GTK module libnotify dlopen regression (FIX IMPLEMENTED / VERIFY)

- **User-observed runtime failure (2026-12-30 11:58):** `rrclient-gtk.so: undefined symbol: ui_notify_message`. Root cause: `gtk.core.c` compiled libnotify calls with `#ifdef USE_LIBNOTIFY` while `rrclient/rules.mk` only linked `gtk.notify.o` when the Make variable `USE_LIBNOTIFY` was exactly `true`. These conditions can disagree when a generated macro remains defined but the optional GTK module object is omitted.
- **Fix:** `rustyrig-client/v1.2.1-pre` `44eb85b8`, `36876acb`, `d6d66086`: define `RR_GTK_HAS_LIBNOTIFY` for GTK module compilation exclusively in the same Make conditional that adds `gtk.notify.o` and libnotify link flags; GTK calls/header use only this module-local guard. When libnotify is off, the existing `GNotification` fallback in GTK core remains. No changes to core/frontend ABI.
- **Regression guard:** `30e3b987`: `rrclient/tests/test_gtk_notify_module.py` asserts consistent build object/feature-guard wiring, but has **not** been executed.
- **VERIFY (user handles builds):** rebuild/reinstall GTK frontend and run with `USE_LIBNOTIFY=false` (no undefined symbol, `GNotification` fallback) and `USE_LIBNOTIFY=true` (libnotify object included, desktop notifications work), check `ldd -r /usr/lib/rustyrig/modules/rrclient/rrclient-gtk.so` only interpreting unresolved core-host symbols in context; actual rrclient module startup must work. No assistant builds/tests/CI; `main` untouched.

## December 30 tested preview promotion and REL-01 / PB-01 follow-up

- **User-approved promotion after successful preview build tests:** merged `rustyrig-client/v1.2.1-pre` into `main` via PR #129, merge commit `15fabee2` (51 preview commits; preserved the existing main-only commit). Also promoted `librrprotocol` PR #22 (`03b2e6b0`), `callsign-lookup` PR #2 (`ded01163`) and `rustyrig-modems-gpl3` PR #5 (`52b5be8e`). The other six source repositories already contained the preview ancestry and had no missing preview commits. Post-merge compare confirms all ten selected source repos have `main` ahead of `v1.2.1-pre`; no force updates. Continue new work on `v1.2.1-pre`; rrpk stays on `master`.
- **PB-01 switch contract coverage:** `librustyrig-patchbay/v1.2.1-pre` `95e6344e` extends `tests/switches.c` to reject connected-input contract mismatches in format and channel count, in addition to existing signal/rate mismatch cases, and verifies disconnected inputs do not constrain the negotiated contract. Test is committed but not run.
- **REL-01 linkage audit:** reviewed GTK module link rules after the observed `ui_notify_message` loader failure. GTK host API symbols intentionally resolve from the `-rdynamic` client executable; RustyUI renderer is an explicit `DT_NEEDED` dependency; libnotify calls now share a module-local guard with the optional object. Remaining REL-01 work is broader module-loader/runtime validation and optional-feature symbol audits; don't add a blanket `--no-undefined` flag because host-provided symbols are intentional.
- **PB-02 review:** the current output-switch spare-row helper derives drawing/hit-test geometry from the same packed row function and retains stable N1..N8 identities. Existing source guard covers this contract; actual dangling-junction/reconnect/fan-out anomalies still require reproducible user snapshots and GTK runtime verification. No speculative geometry rewrite.
- No assistant build/test/CI. User is running the preview build separately. Promote subsequent tested changesets only after explicit approval.

## December 30 REL-01 link-time guard and switch contract test expansion

- `rustyrig-client/v1.2.1-pre` `983b636a`: GTK module link recipe now fails immediately if `nm -D --undefined-only rrclient-gtk.so` still reports `ui_notify_message`. This directly catches the optional-libnotify unresolved import before installation/dlopen; intentional host-resolved API imports remain allowed.
- `4aacdf1a`: extend `test_gtk_notify_module.py` source guard to require the new link-time check.
- `librustyrig-patchbay/v1.2.1-pre` `95e6344e`: switch negotiation tests now cover format and channel-count mismatch, and verify unconnected inputs don't constrain the contract. Existing PB-01 tests already exercise signal and rate mismatch, all four switch classes, payload forwarding and active masks.
- PB-02 source review confirms output-switch spare outlet rendering and hit-testing share the same packed-row helper and preserve stable N1..N8 IDs. Dangling-junction/reconnect reports still need an exact graph snapshot or reproducible interaction; no speculative geometry change.
- **VERIFY:** user rebuild will exercise the new GTK link-time guard. Patchbay test additions are committed but not executed. No assistant build/test/CI.

## December 30 GTK stale-object / incremental rebuild follow-up (IMPLEMENTED / VERIFY)

- User reported the same installed `rrclient-gtk.so` loader error again at 12:17:54: `undefined symbol: ui_notify_message`. The prior feature-guard fix alone did not prove the GTK module had actually been recompiled/relinked/reinstalled.
- **Root cause class addressed:** GNU make does not normally detect a changed compiler command/feature flag as an object dependency. `rustyrig-client/v1.2.1-pre` `ebdfe6df`, refined in `b4898d1b`, adds a GTK build-configuration signature over the effective compiler, compile flags, finalized GTK linker flags, libnotify flags and feature setting. If it changes, GTK module objects and the module target are invalidated before make evaluates targets, forcing recompilation/relink. Signature calculation is after `GTK_LDFLAGS` is finalized.
- The GTK module link recipe now explicitly fails if `nm -D --undefined-only` still finds `ui_notify_message`, preventing a broken module from being silently installed. `d9bc0aab` extends the source regression guard to cover signature placement/invalidation and the link check.
- **VERIFY:** user rebuild should show `[compile-gtk]` for `gtk.core.c` and, if enabled, `gtk.notify.c`, followed by `[link]` for `rrclient-gtk.so`. Check installed module timestamp/path matches build output and `nm -D --undefined-only /usr/lib/rustyrig/modules/rrclient/rrclient-gtk.so | grep ui_notify_message` returns no match. If the error persists after this build, compare installed module hash against freshly linked build artifact; then investigate toolkit install/copy destination rather than source compile flags. No builds/tests/CI by assistant; `main` remains tested baseline.
 
## December 30 REL-01 / PB-02 incremental hardening (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `66138043` fixes the new GTK notify regression guard to inspect the Makefile contents rather than an undefined local variable. The guard itself is source-only and remains unexecuted.
- `d1e66a29` extends the GTK build signature to include the complete GTK module object inventory and GTK renderer link set, in addition to compiler/compile/link/notify flags. This ensures adding/removing an optional object also invalidates stale module objects and relinks the GTK module.
- **PB-02 audit:** Existing routing source has stable switch outlet socket IDs independent of packed display rows, a single shared row calculation for drawing/hit-testing/height, and explicit deletion-intent cleanup distinct from dormant-worker retention. `23a88cc5` extends `test_patchbay_switch_photo.sh` to guard stable outlet IDs, shared wire endpoint identity, deleted-wire filtering/acknowledgement, and intent dropping on explicit node removal. This is regression protection for existing behavior, **not** a fix for a reproduced phantom junction; tester screenshots/repro steps are still needed for that.
- **VERIFY:** Run source guards, rebuild after GTK signature change, confirm `gtk.core.o` recompiles and module links/replaces, test installed module has no unresolved `ui_notify_message`; exercise switch delete/re-add, worker disappearance/reconnect, spare pin and multiway face zoom. No build/tests/CI run by assistant; `main` remains baseline.

## December 30 GTK link recipe quoting correction (FIX IMPLEMENTED / VERIFY)

- User reached the GTK link step after compiling all 101 objects, but Make's shell reported `unexpected EOF while looking for matching '`.
- Cause: end-of-line regex anchors (`# RustyRig — Project Progress, Recovery and Historical Backlog

**Last consolidated:** 2026-12-30. **Tracking home:** rrpk `master` (cross-repository coordination). **Development sources:** `v1.2.1-pre` (preview) and `main` (promoted baseline). On December 30 the user confirmed the integrated sources build and explicitly authorized full preview→main promotion. rrpk itself stays on `master`.

This is the **living cross-project backlog**, reconstructed from RustyRig conversations, implementation handoffs, release notes, and repository spot checks spanning March 2025–December 2026, with some gaps in retrieved conversations (especially early 2026). It is **not a claim that every historical conversation or commit was recovered**. Where completion was only reported in a prior discussion, mark it *implemented / verify* rather than *verified*. Keep detailed subsystem engineering logs in their source repos; update this summary when working on them.

## 2026-12-30 whole-preview promotion to main (DONE: Git merges; runtime verify separately)

- **User confirmation:** local integrated build succeeds; explicitly requested promoting *all* available `v1.2.1-pre` changes rather than only the Place Marker patch. No assistant-initiated CI/build/tests.
- **Merged:** `rustyrig-client` [PR #128](https://github.com/PripyatAutomations/rustyrig-client/pull/128) merge `f2718530`; `librustyrig` [PR #29](https://github.com/PripyatAutomations/librustyrig/pull/29) merge `9a7bd002`; `librustyrig-patchbay` [PR #1](https://github.com/PripyatAutomations/librustyrig-patchbay/pull/1) merge `c23f5203`; `librustyaxe` [PR #37](https://github.com/PripyatAutomations/librustyaxe/pull/37) merge `2cc6962c`; `rustyrig-rrserver` [PR #31](https://github.com/PripyatAutomations/rustyrig-rrserver/pull/31) merge `4526a62d`; `rustyrig-rrbridge` [PR #10](https://github.com/PripyatAutomations/rustyrig-rrbridge/pull/10) merge `79218a6d`; `rustyrig-modems` [PR #11](https://github.com/PripyatAutomations/rustyrig-modems/pull/11) merge `f36a44f6`.
- All seven GitHub comparisons showed main as an ancestor of `v1.2.1-pre` (no divergent main-only commits), so full PR merge was straightforward. **Exception:** repository path `PripyatAutomations/rustyrig-fwdsp` returned GitHub 404 and could not be inspected/promoted; verify its canonical repo name separately. Do not claim it was merged.
- This milestone is a **branch promotion**, not blanket functional completion: keep per-feature `IMPLEMENTED / VERIFY` until user testing, and continue using safe PTT/graph reload gates.

## December 30 map watched-decode visibility (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `3d4e8ade`: map spot rendering now uses two passes through the same SQLite statement, placing own-call/watchlist markers and collision-aware labels before ordinary decodes. This prevents high-volume ordinary traffic from consuming the label budget first. Existing age, layer, mode-symbol, clipping and collision rules remain in effect.
- `28ad8a0e`: recent-decode sidebar also uses high-contrast filled amber/yellow backgrounds with dark bold text for watched/own-call rows, matching map marker semantics.
- Earlier related decoder alerts: `dddbcfd0` distinguishes CQ using own callsign, directed calls with a plausible caller, and plain own-call mentions; treats possible self-spots neutrally rather than claiming impersonation. Only local PTT recency is known; cross-radio TX provenance still remains open.
- **VERIFY (user build/runtime):** dense FT8 map with many more ordinary spots than watched spots, overlapping watched labels, label budget/age/zoom, APRS layer, CQ filters, and light/dark GTK decode sidebar. No build/test/CI run. Do not promote to `main` before tester validation.

## December 30 Layers sidebar mouse-wheel safety (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `7376bac2`: wheel input over map Layers sidebar opacity, line thickness, marker-scale sliders and refresh-minute spin buttons now scrolls the layer list rather than changing a setting under the pointer. Slider dragging and explicit numeric editing remain functional.
- Addresses tester report (luldangs, 10:58): scrolling the settings list accidentally changed horizontal sliders under the cursor. This is deliberately stricter than restricting slider changes to direct hover: even direct hover does not change values with the wheel.
- **VERIFY:** wheel/trackpad over opacity sliders, top settings sliders, refresh spin controls, and whitespace; scroll list should move but values remain unchanged. Also verify drag/keyboard adjustments and HiDPI. User handles builds; no CI/build/tests run and `main` unchanged.

## December 30 QRZ credentials and map callbook hover (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre`: `a104e73d`, `e7cad97a` integrate the existing API Keys dialog's `qrz.xml.username`/`qrz.xml.password` with `/call`/`/qrz`; the canonical `/etc/rustyrig/callsign-lookup.cfg` remains the helper endpoint/cache configuration. Local user credentials are passed to the native helper using a private temporary config, never sent to an rrserver. Existing shared system config also remains usable; connected rrserver fallback is retained.
- `cf656faa`, `cb8e866e`, `cf93ad71`: QRZ command availability and context-menu lookup for saved markers, decoded station spots, and POTA callsigns. A disconnected client without a configured local helper/credential path disables the action.
- `de3fa0a4`, `526dd11a`, `b7a3f6be`, `b75b61e8`: bounded client-session cache populated by received lookup result lines (local helper and rrserver), with public station fields only. Saved, decoded and POTA marker hover tooltips append cached information without network I/O or helper execution. The helper's existing disk cache is separate; this new tooltip cache does **not** reload historical cache records after restart.
- **VERIFY:** API Keys dialog credentials, offline local lookup, server fallback with no local key, disabled action when neither path is available, actual QRZ helper output labels, map hover before/after lookup, and cache behavior after client restart. Native helper must be installed and configured. No build/CI/test run; `main` remains the tested baseline.

## December 30 receiver-relative marker details (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `8fcf6247`, `4d5219b9`, `a6737e25`, `6bd468e9`, `2fe548e5`: map hovers and marker context **Details…** use one great-circle distance/initial-bearing formatter based on the map's already-validated live rig/SDR receiver locations, consistent with the geodesic path overlay and existing preferred distance units (miles/km with the alternative in parentheses).
- Coverage in this pass: saved markers, decoded callsign spots, POTA activators, active/directory receivers, METAR and weather icons, sea-temperature stations, USGS earthquakes, and NASA event markers. The distance formatter names its reference receiver; if spot metadata resolves an unambiguous receiving graph source, only that receiver is shown. Otherwise multiple known receivers may be shown explicitly rather than inventing a source. If none has a location, show unavailable.
- **VERIFY:** GTK hover/click marker hit testing, source-specific decoded spot Details, multiple receivers with independent grid locations, all provider marker families, antimeridian and near-polar bearings, unit preferences and dark/light UI. This is a source-level implementation, **not** a completed runtime audit of every future or dynamically added marker type. No builds/tests/CI run, `main` untouched.

## December 30 builtin map marker Details parity (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `5c8c11ed`: satellite OMM/SGP4 point markers (selected and visible catalog subset), ISS telemetry fallback, solar/antisolar subpoints and station antipode now use shared hit-testing for tooltip and right-click **Details…**. Calculated receiver distance is to the satellite's ground position, not slant range.
- `717ae5a5`: connected graph/rig receiver markers without an SDR directory entry now offer right-click **Details…** based on the same active receiver snapshot already shown on hover.
- `105a70dc`: consistent cached callbook information in saved/decoded/POTA Details dialogs as well as hover, with no network request from hover/Details. `36c0ac50`: opacity-zero/nonrendered reference markers are not interactive.
- **Point-marker audit:** decoded/APRS, saved/user markers, connected rigs/SDRs, SDR directory, METAR/weather, sea stations, earthquakes, POTA, NASA EONET, satellite/ISS, solar noon/midnight and antipode now have receiving-location distance/bearing on hover and right-click Details. Raster/area overlays (NEXRAD, GOES, grayline, weather fields, auroral area, etc.) and measurement/path annotations are *not* point markers; they retain their separate interaction model.
- **VERIFY:** live GTK hit testing, multiple receiver origins, receiver directory overlap, dragged pan/zoom and date line, selected/nonselected satellites (above-horizon filters), satellite ground-track labeling, hidden/zero-opacity layers, cached callbook details and HiDPI. No build/tests/CI run by assistant. Promote to `main` only after user runtime validation.

## December 30 control widget Titles and UI Properties (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `c6fc6d43`: compact controls (numeric sliders/knobs/selectors/CV selectors and toggle switches) have a separately persisted user-editable **Title** property in the provider-backed Properties editor. The visible floating-panel titlebar shows it; old widgets default their title from their existing label. Their graph identity remains `control.<UUID>` and is not renamed when Title changes. Removed the redundant in-widget clickable label/drag strip; normal floating-panel chrome provides the drag handle and its settings/Properties access.
- `fbb8e0a1`: right-click **Properties** on control faces in UI view stays enabled even with disconnected bindings; graph `control.<UUID>` resolves to the existing control property editor instead of accidentally creating another numeric widget. `ccc6f7f9`: Properties shows read-only **Internal name** (`control.<UUID>`) for both switches and other compact controls.
- **VERIFY:** edits and restart persistence (including old saved widgets), switching between UI/routing, right-click on title and interactive knob/toggle/selector faces, disconnected target behavior, graph UUID source wiring, long Unicode titles/HiDPI, panel docking and roll-up, and menu/drag interactions. No builds/tests/CI by assistant; keep `main` as validated baseline.

## December 30 control widget Title regression hardening (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `f72fe241`: toggle-switch transactional Properties updates now prevalidate the new `title` field's length and newline restrictions before applying **any** field. Prevents partial mutation when Title is invalid and other switch properties are changed in the same dialog.
- `00361276`: new opt-in source-level regression guard `rrclient/tests/test_gtk_control_titles.py` covers distinct internal UUID and display title, persistence/restoration, regular panel header replacing the edit strip, provider-backed Title and read-only name descriptors, title prevalidation, and both UI and Routing Properties dispatch.
- **VERIFY:** manual GTK Title edit for switch and numeric control followed by reopen/restart; Properties in UI view when disconnected, right-click graph widget, panel docking/rollup and Unicode title; reject an overlong Title without applying accompanying switch edits. Test file has been added but **not executed**; no builds/CI. `main` untouched.

## December 30 GTK module libnotify dlopen regression (FIX IMPLEMENTED / VERIFY)

- **User-observed runtime failure (2026-12-30 11:58):** `rrclient-gtk.so: undefined symbol: ui_notify_message`. Root cause: `gtk.core.c` compiled libnotify calls with `#ifdef USE_LIBNOTIFY` while `rrclient/rules.mk` only linked `gtk.notify.o` when the Make variable `USE_LIBNOTIFY` was exactly `true`. These conditions can disagree when a generated macro remains defined but the optional GTK module object is omitted.
- **Fix:** `rustyrig-client/v1.2.1-pre` `44eb85b8`, `36876acb`, `d6d66086`: define `RR_GTK_HAS_LIBNOTIFY` for GTK module compilation exclusively in the same Make conditional that adds `gtk.notify.o` and libnotify link flags; GTK calls/header use only this module-local guard. When libnotify is off, the existing `GNotification` fallback in GTK core remains. No changes to core/frontend ABI.
- **Regression guard:** `30e3b987`: `rrclient/tests/test_gtk_notify_module.py` asserts consistent build object/feature-guard wiring, but has **not** been executed.
- **VERIFY (user handles builds):** rebuild/reinstall GTK frontend and run with `USE_LIBNOTIFY=false` (no undefined symbol, `GNotification` fallback) and `USE_LIBNOTIFY=true` (libnotify object included, desktop notifications work), check `ldd -r /usr/lib/rustyrig/modules/rrclient/rrclient-gtk.so` only interpreting unresolved core-host symbols in context; actual rrclient module startup must work. No assistant builds/tests/CI; `main` untouched.

## December 30 tested preview promotion and REL-01 / PB-01 follow-up

- **User-approved promotion after successful preview build tests:** merged `rustyrig-client/v1.2.1-pre` into `main` via PR #129, merge commit `15fabee2` (51 preview commits; preserved the existing main-only commit). Also promoted `librrprotocol` PR #22 (`03b2e6b0`), `callsign-lookup` PR #2 (`ded01163`) and `rustyrig-modems-gpl3` PR #5 (`52b5be8e`). The other six source repositories already contained the preview ancestry and had no missing preview commits. Post-merge compare confirms all ten selected source repos have `main` ahead of `v1.2.1-pre`; no force updates. Continue new work on `v1.2.1-pre`; rrpk stays on `master`.
- **PB-01 switch contract coverage:** `librustyrig-patchbay/v1.2.1-pre` `95e6344e` extends `tests/switches.c` to reject connected-input contract mismatches in format and channel count, in addition to existing signal/rate mismatch cases, and verifies disconnected inputs do not constrain the negotiated contract. Test is committed but not run.
- **REL-01 linkage audit:** reviewed GTK module link rules after the observed `ui_notify_message` loader failure. GTK host API symbols intentionally resolve from the `-rdynamic` client executable; RustyUI renderer is an explicit `DT_NEEDED` dependency; libnotify calls now share a module-local guard with the optional object. Remaining REL-01 work is broader module-loader/runtime validation and optional-feature symbol audits; don't add a blanket `--no-undefined` flag because host-provided symbols are intentional.
- **PB-02 review:** the current output-switch spare-row helper derives drawing/hit-test geometry from the same packed row function and retains stable N1..N8 identities. Existing source guard covers this contract; actual dangling-junction/reconnect/fan-out anomalies still require reproducible user snapshots and GTK runtime verification. No speculative geometry rewrite.
- No assistant build/test/CI. User is running the preview build separately. Promote subsequent tested changesets only after explicit approval.

## December 30 REL-01 link-time guard and switch contract test expansion

- `rustyrig-client/v1.2.1-pre` `983b636a`: GTK module link recipe now fails immediately if `nm -D --undefined-only rrclient-gtk.so` still reports `ui_notify_message`. This directly catches the optional-libnotify unresolved import before installation/dlopen; intentional host-resolved API imports remain allowed.
- `4aacdf1a`: extend `test_gtk_notify_module.py` source guard to require the new link-time check.
- `librustyrig-patchbay/v1.2.1-pre` `95e6344e`: switch negotiation tests now cover format and channel-count mismatch, and verify unconnected inputs don't constrain the contract. Existing PB-01 tests already exercise signal and rate mismatch, all four switch classes, payload forwarding and active masks.
- PB-02 source review confirms output-switch spare outlet rendering and hit-testing share the same packed-row helper and preserve stable N1..N8 IDs. Dangling-junction/reconnect reports still need an exact graph snapshot or reproducible interaction; no speculative geometry change.
- **VERIFY:** user rebuild will exercise the new GTK link-time guard. Patchbay test additions are committed but not executed. No assistant build/test/CI.

## December 30 GTK stale-object / incremental rebuild follow-up (IMPLEMENTED / VERIFY)

- User reported the same installed `rrclient-gtk.so` loader error again at 12:17:54: `undefined symbol: ui_notify_message`. The prior feature-guard fix alone did not prove the GTK module had actually been recompiled/relinked/reinstalled.
- **Root cause class addressed:** GNU make does not normally detect a changed compiler command/feature flag as an object dependency. `rustyrig-client/v1.2.1-pre` `ebdfe6df`, refined in `b4898d1b`, adds a GTK build-configuration signature over the effective compiler, compile flags, finalized GTK linker flags, libnotify flags and feature setting. If it changes, GTK module objects and the module target are invalidated before make evaluates targets, forcing recompilation/relink. Signature calculation is after `GTK_LDFLAGS` is finalized.
- The GTK module link recipe now explicitly fails if `nm -D --undefined-only` still finds `ui_notify_message`, preventing a broken module from being silently installed. `d9bc0aab` extends the source regression guard to cover signature placement/invalidation and the link check.
- **VERIFY:** user rebuild should show `[compile-gtk]` for `gtk.core.c` and, if enabled, `gtk.notify.c`, followed by `[link]` for `rrclient-gtk.so`. Check installed module timestamp/path matches build output and `nm -D --undefined-only /usr/lib/rustyrig/modules/rrclient/rrclient-gtk.so | grep ui_notify_message` returns no match. If the error persists after this build, compare installed module hash against freshly linked build artifact; then investigate toolkit install/copy destination rather than source compile flags. No builds/tests/CI by assistant; `main` remains tested baseline.
 
## December 30 REL-01 / PB-02 incremental hardening (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `66138043` fixes the new GTK notify regression guard to inspect the Makefile contents rather than an undefined local variable. The guard itself is source-only and remains unexecuted.
- `d1e66a29` extends the GTK build signature to include the complete GTK module object inventory and GTK renderer link set, in addition to compiler/compile/link/notify flags. This ensures adding/removing an optional object also invalidates stale module objects and relinks the GTK module.
- **PB-02 audit:** Existing routing source has stable switch outlet socket IDs independent of packed display rows, a single shared row calculation for drawing/hit-testing/height, and explicit deletion-intent cleanup distinct from dormant-worker retention. `23a88cc5` extends `test_patchbay_switch_photo.sh` to guard stable outlet IDs, shared wire endpoint identity, deleted-wire filtering/acknowledgement, and intent dropping on explicit node removal. This is regression protection for existing behavior, **not** a fix for a reproduced phantom junction; tester screenshots/repro steps are still needed for that.
- **VERIFY:** Run source guards, rebuild after GTK signature change, confirm `gtk.core.o` recompiles and module links/replaces, test installed module has no unresolved `ui_notify_message`; exercise switch delete/re-add, worker disappearance/reconnect, spare pin and multiway face zoom. No build/tests/CI run by assistant; `main` remains baseline.

) in GNU Make recipe commands were not escaped as `$`; Make consumed the dollar before invoking the shell and corrupted recipe quoting.
- `rustyrig-client/v1.2.1-pre` commits `4cf57c45` and `1980b345` escape the regex end anchors in the GTK unresolved-symbol and duplicate-renderer link checks.
- **VERIFY:** rerun the GTK build/link. Expect link command to complete, post-link `nm` checks to execute, and a fresh `rrclient-gtk.so` to be packaged/installed. No assistant build/test/CI; `main` untouched.

## December 30 GTK floating-panel visibility sync pedantic warnings (FIX IMPLEMENTED / VERIFY)

- User reported `-Wpedantic` warnings in `gtk.floating-panel.c:3563`: GLib `g_signal_handlers_block_by_func/unblock_by_func` macros pass a function pointer through a `gpointer` parameter, which ISO C diagnoses.
- `rustyrig-client/v1.2.1-pre` `ad91ae38` replaces that by-function blocking with a per-widget `rr-visibility-sync` guard. Both visibility toggle callbacks ignore programmatic synchronization; user interactions still persist normally. `7b83699b` removes the now-unused callback context variable.
- **VERIFY:** rebuild GTK floating-panel object; confirm the two pedantic warnings disappear and visibility checklist still synchronizes "All tabs" and per-tab states without recursive persistence. No build/test/CI run by assistant; `main` untouched.

## December 30 GTK linker recipe quoting and QRZ argv warning (FIX IMPLEMENTED / VERIFY)

- User's rebuild reached the link recipe but again failed with shell `unexpected EOF while looking for matching '`. Inspection found two remaining unescaped Make recipe regex anchors and a duplicate `ui_notify_message` check.
- `rustyrig-client/v1.2.1-pre` `61912285`: removed the duplicate notification check, changed the unresolved-symbol test to a fixed-string grep, and escaped the renderer regex end anchor for Make (`$`). This removes the shell-quoting failure path from the notification check and retains a duplicate-renderer check.
- `23d27996`: explicitly casts the static `"qrz"` argv token to `char *`, matching the legacy `cmd_qrz(int,char **)` interface and removing the reported discarded-const warning in `gtk.map.c`.
- `c3c16b1b`: extended the source regression guard to catch unsafe Make dollar anchors and duplicate notify checks.
- **VERIFY:** rerun link; ensure recipe completes and module checks execute; verify QRZ warning gone. If shell quoting still fails, capture the expanded command using `make -n` and inspect exact recipe line. No build/test/CI run by assistant; `main` untouched.

## December 30 GTK notification provider symbol mismatch (IMPLEMENTED / VERIFY)

- User confirmed libnotify is selected in menuconfig, but link guard reports unresolved `ui_notify_message`. This proves the previous Make condition and generated GTK compile feature state are not reliably aligned in the packaging build.
- **Robust fix:** `rustyrig-client/v1.2.1-pre` `caa09ddd` always adds `gtk/gtk.notify.o` to the GTK module. `3e096253` makes that provider compile real libnotify implementations when `RR_GTK_HAS_LIBNOTIFY` is enabled, and otherwise provide ABI-complete no-op stubs (without including libnotify headers). `7241afff` makes the public notification header conditional on the module feature flag. `6fd614b4` removes a duplicate include. `4f8fa749` extends source-level regression guards for the always-linked provider and stub.
- This avoids unresolved symbols if optional feature configuration is disabled/mismatched, while preserving real notifications when the flag is correctly enabled. **Important:** if the next build succeeds but notifications don't appear, inspect the actual effective `USE_LIBNOTIFY`/GTK_CFLAGS and ensure `RR_GTK_HAS_LIBNOTIFY=1` is set; do not treat stub linkage as proof that the user's selected libnotify option was honored.
- **VERIFY:** rebuild GTK module; expect `gtk.notify.c` in object list and no unresolved symbol. With libnotify selected, verify compile command includes `-DRR_GTK_HAS_LIBNOTIFY=1`, `pkg-config --cflags/--libs libnotify`, and desktop notifications function. No build/test/CI run by assistant; `main` untouched.

## December 30 GTK notification API urgency decoupling (FIX IMPLEMENTED / VERIFY)

- User rebuild exposed `NOTIFY_URGENCY_NORMAL` undeclared in `gtk.decoders.c` after making libnotify headers optional. That constant belongs to libnotify and must not leak into backend-neutral GTK call sites.
- `rustyrig-client/v1.2.1-pre` `d8c6e10b` adds public `RR_UI_NOTIFY_URGENCY_*` values to `gtk.notify.h`, independent of libnotify headers. `73779305` and `3a93ab4f` update decoder and core call sites to use the neutral normal urgency. The libnotify implementation maps the matching numeric values to libnotify urgency constants internally.
- `9f18f4e6` extends source regression coverage to ensure the public header doesn't include libnotify and decoder call sites don't use libnotify constants.
- **VERIFY:** rebuild GTK decoder/core objects; confirm the undeclared urgency error is gone and notifications work when enabled. No build/test/CI run by assistant; `main` untouched.

## December 30 OPT_NOTIFY feature plumbing (FIX IMPLEMENTED / VERIFY)

- User correctly noted `OPT_NOTIFY` was enabled in rrpk menuconfig, but the GTK build still compiled the no-libnotify stub. Root cause: rrpk's `OPT_NOTIFY` only installed `libnotify-dev`; it was not forwarded into RustyRig's `USE_LIBNOTIFY` Make variable. `config/rrclient.config.json` defaults `features.libnotify=false`, so the generated config overrode the user's expectation. The prior comment explicitly said the SDK selection did not enable the source feature.
- **Fix:** rrpk `e4e3ebc3` clarifies the option as enabling the actual GTK feature; `6fb910ac` exports `RRPK_OPT_NOTIFY` into the Debian build. RustyRig client `94a391a8` maps that selection in `debian/rules` to `USE_LIBNOTIFY=true` on the inner Make invocation, which enables `RR_GTK_HAS_LIBNOTIFY=1`, libnotify cflags/libs, and the GTK build signature.
- `rustyrig-client/v1.2.1-pre` `7d25039e`, `339781c5`, `7aa64d3c` extend source guards to keep libnotify API usage inside `gtk.notify.c`, behind `RR_GTK_HAS_LIBNOTIFY`, while retaining a no-op stub when disabled.
- **VERIFY:** with `OPT_NOTIFY=1`, Debian build must compile GTK notification provider with `-DRR_GTK_HAS_LIBNOTIFY=1`, link `-lnotify`, and include the real implementation. Confirm `pkg-config --modversion libnotify`; inspect verbose compile/link commands. With option off, compile the stub and do not require libnotify headers/libs. No build/test/CI run by assistant; `main` source branch untouched.

## December 30 menuconfig flow and optional GTK notifications (IMPLEMENTED / VERIFY)

- **Menuconfig UX:** `d208fe22` moves compiler job count and GNU Make load limit prompts to the final configuration page, after target/features/optional package choices. Server/client-specific add-on pages remain conditional on selected targets; optional packages are now built dynamically so GTK notifications only appear for client+GTK, Hamlib/GPSD tools only for server+their backend, RTL tools only when an applicable target/backend is selected, and client ALSA tools only for client builds. `8c647bbd` adds source-level menuconfig regression checks. User requested target-specific options be hidden when their target is not selected.
- **Notifications:** OPT_NOTIFY is a true optional GTK feature, not a runtime stub. rrpk forwarding from `6fb910ac` plus client Debian mapping `94a391a8` enables `USE_LIBNOTIFY=true`. The client build only adds `gtk.notify.o` when enabled and fails early if the libnotify SDK is unavailable. Call sites are compile-guarded; disabled builds omit the provider and never call it. See client commits `e7ce537a`, `cf47dc63`, `6284c76f`, `33901b80`, `64a5f53d`, `bbf82cda`, `3d7b0d12`, `10797ad9`, `c3d3f268`.
- **VERIFY:** run rrpk menuconfig manually and confirm jobs/load are last, and target/backend-specific options disappear when selections are off. Rebuild client with OPT_NOTIFY both on/off: on must compile with `RR_GTK_HAS_LIBNOTIFY=1` and link libnotify; off must omit `gtk.notify.o` and all notification calls. No builds/tests run by assistant; source development remains on `v1.2.1-pre`, rrpk on `master`.

## December 30 PB-01 switch forwarding contract coverage (IMPLEMENTED / VERIFY)

- `librustyrig-patchbay/v1.2.1-pre` `36577abe` extends `tests/switches.c`: the opaque-payload forwarding API now has explicit negative cases for arrival-contract mismatches in **signal, format, rate and channel count**. Every mismatch must fail before invoking the downstream emit callback and leave the emitted mask empty.
- This strengthens the final delivery boundary in addition to existing negotiation tests for mixed connected inputs. No switch runtime behavior changed.
- **VERIFY:** run patchbay switch tests on the normal SDK test path; no assistant build/tests/CI. User continues testing REL-01 separately; `main` untouched.

## December 30 REL-01 / PB-01 regression follow-up (IMPLEMENTED / VERIFY)

- **PB-01:** `librustyrig-patchbay/v1.2.1-pre` `36577abe` adds explicit negative tests at the opaque-payload switch forwarding boundary for mismatched signal ID, format, rate and channel count. Each mismatch must be rejected before the emit callback and leave the emitted mask empty. Runtime switch implementation unchanged.
- **REL-01 / OPT_NOTIFY:** rrpk `a05e9c9e` asserts OPT_NOTIFY is only offered for Client+GTK and that build-debs exports the selected value as `RRPK_OPT_NOTIFY`. Client `009f35cc` asserts Debian rules translate that value into `USE_LIBNOTIFY` for the inner Make invocation. This closes a missing regression gap in the feature plumbing but does not replace tester build verification.
- **VERIFY:** run the patchbay switch test and source guards through the normal tester workflow; verify notification on/off builds. No assistant builds/tests/CI; `main` unchanged.

- **REL-01 regression-guard correction:** Client `v1.2.1-pre` `fedb90cc` fixes an over-escaped Python regex in `test_gtk_notify_module.py`. The prior pattern searched for a literal backslash rather than matching a word boundary, so it could miss accidental libnotify API calls outside the optional backend. The guard now actually scans all GTK C/header files for `notify_init`, `notify_uninit`, and `notify_notification_*` use outside `gtk.notify.c`. Test source only; not executed.

## December 30 optional whiptail configuration frontend (IMPLEMENTED / VERIFY)

- `packaging/menuconfig.sh` `900fdd9f` no longer offers to install whiptail automatically. If called without whiptail it clearly says the dependency is optional and execs the existing plain-text `config-prompts.sh` path.
- `toolkit` `e45b3381` now gives the same actionable message when `./toolkit menuconfig` selects prompt mode: install the distro's `whiptail`/`libnewt` package and rerun the command to use the full-screen interface. The first-run installer already falls back to prompts and does not require whiptail.
- `README.md` `8aceabd5` documents whiptail as optional; `tests/test-menuconfig.sh` `384bd622` guards against reintroducing automatic whiptail installation.
- **VERIFY:** shell/test suite not run here. Normal install, menuconfig with/without whiptail, and direct menuconfig-script fallback remain for tester verification. No source repositories or main branches changed.

## December 30 GTK link-stage Bash quoting failure (FIX IMPLEMENTED / VERIFY)

- User reported GTK objects compiled and `rrclient` linked, but the GTK module link target failed with Bash `unexpected EOF while looking for matching '"'`.
- Root cause in `rustyrig-client/rrclient/rules.mk`: `GTK_BUILD_SIGNATURE` used `$(shell printf ... '$(CFLAGS_RRCLI)' ...)`. `CFLAGS_RRCLI` includes a deliberately nested quoted define, `-DRRPB_MODULE_DIR='"..."'`, which terminates the shell's single-quoted argument and leaves an unmatched double quote. This is evaluated while Make expands the GTK build signature; the later link rule was misleadingly where the diagnostic surfaced.
- Fix: client `v1.2.1-pre` `23ac2cae` has GNU Make write all effective flags directly to a signature-input file using `$(file ...)`, then hashes the file. No compiler flags are interpolated into shell source. `681186fb` adds a regression guard to `test_gtk_notify_module.py`.
- **VERIFY:** user should retry the same Debian/toolkit build. No build or test run by assistant; `main` unchanged.

## December 30 automatic patchbay control pin ranges and step suggestions (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `e8793ec0`, `2c0ae968`: compact controls now adopt utility pin `has_range/minimum/maximum/step` descriptors as inherited hints at control creation, restore/rebind and drag-to-pin connection. Hints are persisted independently from explicit override flags. User-defined minimum/maximum/step remain authoritative; disabling an override resumes the pin's metadata. LV2 low/high/step hints continue through the same effective range path. Empty pin units are preserved rather than defaulting to dB.
- `rrclient/audio.blocks.c` `7671fbdd`, `01211fc8`: Beep Buster SENSITIVITY advertises 0..10 with a suggested step of 0.1, allowing finer adjustment of its sensitivity.
- Regression guards: `test_gtk_control_pin_hints.py` `ee48bb4d`, delimiter correction `3c64c5c5`, run from `test_utility_single_executor.sh` `e9c1a860`.
- **VERIFY:** user to test Beep Buster control creation and drag binding, range/step overrides and clearing, restored settings, empty units, and LV2 property controls. No builds/tests/CI run by assistant; `main` untouched.

## How to maintain this file

- **DONE** = implementation exists and a tester has established it works in the intended environment; **IMPLEMENTED / VERIFY** = committed or previously reported, but complete integration/runtime verification is missing; **ACTIVE** = partially wired / incomplete; **TODO** = requested but not demonstrably implemented; **INVESTIGATE** = historical idea, status unknown, determine whether still wanted/relevant; **REGRESSION** = known failure or behavior to restore.
- Preserve backlog IDs; close with evidence (repository, branch, commit, user test, or link), date, and remaining caveats. Never mark a feature DONE merely because code was committed.
- **Bundle small related tasks** with each implementation pass: when working on routing, also look for wire/UI/switch issues; when working on map, include legend/layer/HiDPI issues; when touching packaging, include install/config/optional-package sanity. Avoid broad unrelated refactors.
- Respect boundaries: no builds/CI unless explicitly requested; the user builds and tests regularly. Patchbay implementations belong in `librustyrig-patchbay`, host neutral for GTK/TUI/rrserver. GStreamer only through `rustyrig-fwdsp`. Modem workers native C/C++ only—no Node/npm/JS/WASM modem bridges. Preserve graph UUIDs/wires/state and PTT safety. Never remove optional system packages during rrpk uninstall.
- Each session: (1) pick 1 primary issue and 1–3 adjacent small issues; (2) confirm actual source state; (3) record commits here; (4) distinguish compile/tester validation; (5) promote the full `v1.2.1-pre` branch state to `main` when the user confirms a successful build. The user owns build verification; assistant does not run builds/CI unless explicitly asked. Keep subsequent work on `v1.2.1-pre` and rrpk on `master`.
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
- [ ] **REL-06 (P1, ACTIVE):** Verify a successful user-run `v1.2.1-pre` build, then promote the full current preview branch to `main` (user's approved build-gated policy, updated Dec 31). Preserve both histories and resume development on preview afterward. rrpk remains on master. Audit selected source repositories, retire v1.2.0 temporary quarantine when appropriate, and do not run assistant builds or CI unless requested.

## Patchbay, audio graph and editing (bundle with adjacent UI fixes)

- [ ] **PB-01 (P1, REGRESSION):** Switch 1→N / N→1, A/B: one negotiated data signal type per instance (PCM/CV/etc.), separate SELECT CV input/widget/dropdown/script, stable spare/numbered pins, no fixed eight visible, grow downward, reject mixed types, valid fan-out and modem input wiring.
- [ ] **PB-02 (P1, REGRESSION):** Spare-pin diagonals, phantom/wandering junction dots, wires crossing unnecessarily, dangling wires after block deletion/readdition, reconnect to consumers, no unrelated resamplers auto-inserted, move labels above controls, remove obsolete gain slider.
- [ ] **PB-03 (P1, ACTIVE):** AUTO sample rate for all relevant DSP; HQ 44.1/48 kHz and LQ 16 kHz, no hard-coded 48k, no hidden resampling; pause graph for clock changes and show dashed red incompatible wires. Beep Buster HQ/BYPASS state; verify mono L/R fan-out and output to both channels.
- [ ] **PB-04 (P2, ACTIVE):** IC definitions/instances: one reusable interior definition and **one separate IC instance per placement**, conversion confirmation, proper pin export/labels, nested editing, stable reload/state and scripting; move Convert Page to IC under Add > Special.
- [ ] **PB-05 (P1, REGRESSION):** All blocks click-to-place (including paired trunks), keep selection until explicit click-release, pan and zoom without accidental drop, click-to-place regression tests, persist across restarts.
- [ ] **PB-06 (P2, ACTIVE):** Routing UI: compact toolbar, Find Block search Ctrl-F/F3, page-scoped search default, page colors, Remote tab on far right; wire-end A/Z callouts collision-free, HiDPI fonts/spacing, correct L-inside/R-outside, context menus, confirmation dialogs, clipboard/PNG whole-graph capture with grid/theme.

- [ ] **UI-PANEL-VIEWS (P2, IMPLEMENTED/VERIFY):** Shared floating-panel per-tab state now snapshots/restores floating position, size, zoom, opacity, roll, minimized/hidden/pin flags, and dock edge/position/dimensions. Panel settings > Visibility has per-known-tab checkboxes plus All tabs (including new tabs), Select all known and Unselect all. Explicit allowlists determine new-tab defaults; one live GTK widget/decoder is reused rather than cloned. Source commits on `rustyrig-client/v1.2.1-pre`: `521a903b`, `e01a2f30`, `38a847c9`, `3ab799db`, `6a7ebb16`, `32c6d160`, `3dc3267b`, `93e365a7`, `cfbf8ebf`, `7882646a`, `8e9ee0c3`. Needs local compile/GTK verification; test tab switching while rolling, moving, docking, hiding, zooming and minimizing (especially Channel Memories and VFO). Dedicated Send to > New tab attachments remain a separate rooted-workspace workflow; do not claim those are yet cloned across tabs.
- [ ] **PB-PAGE-MANAGE (P2, IMPLEMENTED / VERIFY; Dec 31):** Manage Pages now owns page deletion (selected row, stable page ID, Page 1 protected, existing destructive confirmation with optional removable-block deletion) across Local/Remote. Direct Delete Current actions were removed from page dropdowns, properties and canvas. Shared dialog in `librustyaxe/v1.2.1-pre` commits `f1078724`, `73faf81f`; client handlers `rustyrig-client/v1.2.1-pre` `9f5a7c60`, `03091bb9`, `894fcc67`, `2488406e`. Added opt-in GTK manager fixture `librustyaxe` `5c283c81`, `f3c37431`; source-only/unverified, user handles builds.
- [ ] **UI-COMPACT-ROLL (P2, IMPLEMENTED / VERIFY; Dec 31):** Small floating widget roll control moved into overflow `…` menu; label toggles Roll Up / Roll Down. Rolled compact widget temporarily exposes the titlebar overflow so it remains recoverable; separate roll button no longer packed. Client commits `70167746`, `600a9fe3`, `0923dc22`; regression fixture/guard updates `881ad759`, `44aca12e`. Source-only/unverified: test first-time roll, switching tabs, docking and Channel Memories.
- [ ] **PB-07 (P2, ACTIVE):** LV2 browser empty or too large on HiDPI; plugin discovery/host modules, shrinkwrapped responsive dialogs, drag/drop and runtime behavior.
- [ ] **PB-08 (P1, ACTIVE):** Remote Trunk MESSAGE/RPC status/health (connected, peer, key verified, signed/encrypted, timeout, error), negotiated PCM transport, fwdsp codec worker lifecycle, incompatible-rate behavior, kbit/s estimates, reconnection. Distinguish *working RPC transport* from unfinished PCM transport.
- [ ] **PB-09 (P2, TODO):** CV SELECT rich widget, logic-gate and LED/voltmeter properties, generator output to any suitable PCM pin, persistent counters including zero instead of missing placeholders.
- [ ] **PB-10 (P2, TODO):** TUI feature parity for routing editors, graph controls, properties, missing-module visibility, remote administration; all modules must remain GTK-independent.

## Mesh, identities, administration and remote services

- [ ] **PB-TRUNK-HEALTH (P2, IMPLEMENTED / VERIFY; Dec 31):** Remote Trunk status now reports `unwired` immediately when a local paired PCM lane has no cable, instead of misleading `pending`. Authenticated codec agreement alone never yields `compatible` unless at least one local PCM direction has a reciprocal peer lane. Tooltip says local **or** peer route unwired. Commits: `rustyrig-rrserver/v1.2.1-pre` `2c094872`, `fce28444` (static regression guard); `rustyrig-client/v1.2.1-pre` `4d14fc4c`. No live PCM transport is implied or implemented by this status change; build/two-server verification pending.
- [ ] **PB-TRUNK-DUAL (P1, SOURCE IMPLEMENTED / VERIFY; Dec 31):** Server control-plane probes now exchange canonical v2 offers carrying independent configured LQ and HQ codec/rate/channels with **actual saved** TX/RX directions for each lane, and validate nonce, authenticated peer, endpoint, freshness and graph generation. Per-lane PCM candidate admission requires matching codec/rate/channels and exactly reciprocal wired direction; old unqualified admission refuses ambiguous dual-lane configs. Status reports dual-pending, partial, mismatch or compatible without implying live media; client tooltip follows. Commits on `rustyrig-rrserver/v1.2.1-pre`: `e787d798`, `30a97bca`, `bac97fc0`, `78ab8657`; `rustyrig-client/v1.2.1-pre`: `6a563f1f`; `librustyrig/v1.2.1-pre`: `de1a940e`. Older fail-closed dual status commits `03b5f813`, `6e16d345`, `68880814` superseded. **Remaining:** compiled and live two-server tests, independent LQ/HQ worker/session startup, actual PCM transport, metrics, reconnect and PTT safety. No builds/CI run.
- [ ] **NET-01 (P1, ACTIVE):** Finish full protocol-profile baseline: current full RustyRig is oldest supported full protocol; remove redundant feature-gating in full-peer paths without breaking hardware/service readiness and grants. LWP (ESP32-class) is future **explicit** restricted profile, never a silent downgrade.
- [ ] **NET-02 (P1, ACTIVE):** Signed catalog/resource snapshots and explicit live subscriptions; verify ownership, revision, signer enrollment, anti-replay, key rotation/revocation and destination-side method grants across multi-hop connections. No auto-execution of arbitrary scripts/PTT.
- [ ] **NET-03 (P1, ACTIVE):** Secure remote RPC, MESSAGE trunks, per-message `secure` flag, default checkbox, script API, symmetric encrypted replies and status; implement fail-closed behavior, bound message size, authenticated context and replay tests. Extend audited admin privacy to every operation that carries sensitive data.
- [ ] **NET-RPC-TTL (P2, IMPLEMENTED / VERIFY; Dec 31):** Independent RPC service dispatcher now rejects expired or >60-second lifetime requests before handler invocation or replay-cache allocation, even if a caller bypasses server admission. Matched existing `rpc.pending` admission bound; added exact-edge and oversized-expiry regression cases. `librustyrig/v1.2.1-pre` commits `5e9dc8d0`, `7b5d3a0a`. Source-only; no builds/CI. Does not substitute for end-to-end signed/encrypted mesh tests.
- [ ] **NET-04 (P2, ACTIVE):** Minimal debconf-generated rrserver bootstrap (domain, station.name, callsign/grid, ACL), preserve optional static configs/overrides permanently; persistent SQLite defaults, signed catalog admin-only discovery; Config > Remote validated editor and staged/restart semantics. Test real permissions and secrets never leaking.
- [ ] **NET-05 (P2, TODO):** Cross-server graph backtrace/trunk tracing and server RPC method discovery, explicit receive/service subscriptions, versioned graph snapshots, scripting for routing + repeater and TDoA distributed workloads.
- [ ] **NET-06 (P1, INVESTIGATE):** Native non-Mongoose WebSocket/TLS transport completeness, reconnect, signed identities and certificate enrollment, invitation redemption, WebTransport/QUIC exploration; confirm current default backend before modifying.
- [ ] **NET-07 (P2, TODO):** TX/PTT ownership lease, safe half-duplex talkback and PTT interlock across remote rooms, direct/proxy voice route, no duplicate stream workers; retain authenticated user-level authorization.
- [ ] **NET-08 (P3, TODO):** Define LWP minimal message/catalog/control subset for ESP32 or small embedded nodes, separate explicit handshake, restricted capability and trust gateway; **never** treat an old/full peer as LWP.

## SDR, radios, TCI, DSP and modems

- [ ] **RAD-01 (P1, REGRESSION):** SDR room naming `-sdr#`, correct room chooser, remove extra Resource Explorer tree layer, RX-only arbitrary SDR VFO assignment, simultaneous multiple headphone/audio destinations; remove orphan legacy rooms safely.
- [ ] **RAD-02 (P1, ACTIVE):** TCI backend/listener: multiple rigs/vRig bind/port/WSS, discovered room pins, RX/TX audio and IQ/waterfall, sample rates and demand subscriptions; TCI/SDR interoperability and AM demodulation regression.
- [ ] **RAD-03 (P1, REGRESSION):** Modem worker discovery/restart after reinstall, renamed modules/ABI, modem tab duplicate numbering, SSTV terminal tab, FT8 decode count/rate regression, input routing from switches, decoder frequency propagation.

- [ ] **RAD-SSTV-UI (P2, SSTV gallery/UI — IMPLEMENTED/VERIFY):** `rustyrig-client/v1.2.1-pre` commits `97776303`, `0b347bf9`, `2100b486`, `373bddf9`, `90388674`, `0cde70e2`, `210afced`: SSTV now has dedicated GTK FlowBox image gallery, 96–640 px size slider, Clear gallery (does not delete PNGs, active reception preserved), bounded 300-item in-memory history, per-picture reversible manual slant slider and opt-in conservative Auto correction after completion; raw reconstructed full-resolution image retained per tile and archived PNG remains unmodified. **Source-only, unbuilt/unverified**; verify overnight image receipts, grid reflow, slider responsiveness, archived PNGs under `~/rrfiles/Downloads/SSTV/`, Clear while receiving, skew direction/confidence and memory. Auto skew heuristic is deliberately conservative and may decline correction; do not claim guaranteed detection. Tester luldangs 2026-12-29, screenshot https://stuff.pics/temp/sstv-rx.png. Further improvement: archive browser/load older gallery images after restart, corrected-image export as separate file, coverage of slant-detection fixtures.
- [ ] **UI-CHANNEL-ROLL (P1, REGRESSION / VERIFY):** Channel Memories loses its tree contents or won't raise after roll-up → navigation between routing/tabs → roll-down. Shared floating-panel scroller layout invalidation/deferred raise committed in `rustyrig-client/v1.2.1-pre` `d5a9a199`; GTK regression fixture `2746561b` added. **Needs user build and live verification** (no build/CI run). Original report/screenshot: https://stuff.pics/temp/channel-memories-blank.png.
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
- [ ] **UI-AF-PCM-DROP (P2, SOURCE FIX / VERIFY; Dec 31):** Fixed the shared mono PCM gesture planner's exclusion of AF Waterfall view blocks. An AF tap with Auto now binds at its actual upstream native PCM rate (8–192 kHz), rather than inheriting its legacy 16 kHz utility label; fixed-rate AF only admits matching input clocks. Saved-link invalid-state checks follow the same rule, so valid 48 kHz -> AF is not dashed as an artificial 48-to-16 mismatch. GTK regression coverage includes native HQ Auto/fixed validity. `rustyrig-client/v1.2.1-pre` `530bcc47`, `815fd985`, `c4395dfa`. Test local.sdr.A and proc.utility.* source directions, stereo inputs, and resampler absence.
- [ ] **UI-AF-WATERFALL-DETAIL (P2, SOURCE IMPLEMENTED / VERIFY; Dec 31):** AF waterfall screenshot showed comb-like bar peaks and chunky/noisy spectrogram at 0–3 kHz. GTK AF renderer now interpolates FFT dB bins at screen-pixel frequencies, paints an antialiased continuous filled spectrum contour in Bars styles, and rasterizes the palette at up to 4096 viewport pixels with adjacent-history frame blending and bilinear scaling. FFT resolution, rate negotiation, palette, zoom/pan, source audio, and RF rendering are unchanged. `rustyrig-client/v1.2.1-pre` commits `23ff568e`, `63bb1e56`, `d676e87b`. Source-level regression guard updated; user-run build/visual comparison and performance check still required.
- [ ] **UI-AF-AUTO-NATIVE-RATE (P1, SOURCE FIX / VERIFY; Dec 31):** User reports AF Waterfall Auto shows no spectrum until explicitly choosing 48 kHz. AF port descriptors now declare 0 Hz only in Auto (fixed declarations retain 16/44.1/48 kHz), and published audio-graph sink input clock is unconstrained for Auto / exact for fixed. Passive AF packet feed now favors the producer's registered native rate when the same logical source dispatches both HQ and compatibility-rate frames, preventing repeated FFT-history resets; still no hidden resampler. Also corrected stale/orphaned AF trunk legs that couldn't be detached when the input was actually unbound (preserve unrelated live input). RustyUI Wires context-menu tooltips removed because they obscure disabled items. Source commits `rustyrig-client/v1.2.1-pre` `48007afd`, `8d2bb647`, `e45070b4`, `4f4984ee`; `librustyaxe/v1.2.1-pre` `b54b563c`. No builds/CI. Verify AF Auto at 16/44.1/48, fixed mismatches, disconnect-all and manual inputs across restart.
- [ ] **UI-TRUNK-WIRE-DISCONNECT (P1, SOURCE FIX / VERIFY; Dec 31):** Tester reports double-click and Disconnect All fail on some persistent trunk.2.A / AF waterfall `proc.utility.2` legs, including after restart. Local bulk Disconnect All now includes persisted paired-trunk legs (previously only counted normal snapshot links) and walks PCM links from end to start to avoid skipping connections when the live array compacts. AF trunk detach has a fail-closed fallback: when a direct source->sink snapshot edge is absent, verify the core-owned waterfall input (source_a/source_b and exact L/R channel) before requesting an empty I/J binding, then retire only the matching trunk leg; unrelated runtime bindings remain protected. Source commits `rustyrig-client/v1.2.1-pre` `fcbd377b`, `89dacab9`, `02250740`; no builds/CI. **Separately investigate** modem PCM reaching decoders without any visible source route (core/snapshot reconciliation, possible legacy capture path), using user live trace; do not mark that discrepancy fixed.
- [ ] **UI-WIRE-OFFSCREEN-LABELS (P2, SOURCE FIX / VERIFY; Dec 31):** Persistent A/Z wire labels now obey the existing “Show off-screen wire endpoint names” preference: when both endpoints are visible in the graph viewport, suppress redundant on-canvas name plates that obscured trunk and speaker wiring. Labels remain eligible when an endpoint is off-screen. Shared GTK wire-label logic affects Local and Remote without altering topology or hover details. `rustyrig-client/v1.2.1-pre` commits `74587701`, `40700349`. No builds/CI run; user rebuilding separately.
- [ ] **RRPK-DEB-CHANGELOG-RECOVERY (P1, SOURCE IMPLEMENTED / VERIFY; Dec 31):** Source updates now detect an interrupted Debian package build leaving only a generated `+rN` version suffix in tracked `debian/changelog`. Preflight compares the rest of the file byte-for-byte against current HEAD, skips staged edits and live packaging locks, keeps a safety copy under `.git/rrpk-recovered-changelog`, and restores the committed changelog before updating. Non-generated edits still hard-stop instead of being overwritten. `rrpk/master` commits `963699ed`, `e90c78cd`, `88eb51e4`, `a1aacc81`, `a4085e22`; regression fixture added, no builds or CI run.
- [ ] **UI-SPEAKER-HQ-ALLEYS (P2, SOURCE FIX / VERIFY; Dec 31):** On stereo PCM fan-in to one sink (e.g., Trunk A and Trunk B both feeding `local.dsp0.speaker.hq`), the shared renderer now ranks distinct source blocks by actual Y/X geometry and chooses a separated producer corridor, with independent L/R turns inside each group. Upper source takes the nearer-to-sink turn; lower source turns earlier, retaining existing per-socket fan-in junction and collision checks. Targeted GTK geometry fixture models the dual-trunk speaker layout and asserts distinct ordered aisles. `librustyaxe/v1.2.1-pre` commits `87e561c1`, `d6bf86df`. Source-only; test screenshot at multiple zooms, rearranged blocks, and branches to meters. User handles builds/CI.
- [ ] **UI-TRUNK-HOVER-ROUTES (P2, SOURCE FIX / VERIFY; Dec 31):** Local and Remote trunk hover tooltips now show only label, A/Z pages and circuit/spare counts rather than listing every long A/Z endpoint or explanatory paragraphs; full wiring remains in properties. The shared obstacle router now reserves occupied intermediate cable aisles for mixed live/inactive wires sharing a source or destination, exempting only their short physical terminal leads. This is intended to prevent cyan/red dash overpaint and retain visible branch/splice points. `rustyrig-client/v1.2.1-pre`: `21359c92`, `59b054f0`; `librustyaxe/v1.2.1-pre`: `fcf1bd80`. Source-only, visual tests required at multiple zooms, especially trunk.1.A, trunk.2.B, meter.voltage.2, and speaker.hq. No builds/CI.
- [ ] **UI-INACTIVE-WIRE-ALLEYS (P2, SOURCE FIX / VERIFY; Dec 31):** Count inactive and live links from the same PCM output together for a short shared source trunk with an explicit red-outlined branch dot. At shared mixer input sockets, mixed-status producers use separated arrival lanes almost to the socket (12px common terminal) instead of long overpainted red-dashed/cyan runs; preserve same-state route behavior. Existing GTK renderer fixture now checks mixed-status fan-in. `librustyaxe/v1.2.1-pre` `f19aad38`, `8392c01d`, `76d5875d`. Verify `local.mix.rx.lq`, `local.mix.rx.hq`, and AF viewer routing visually at multiple zooms. No build/CI run.
- [ ] **UI-MODEM-AF-PROPERTIES (P2, SOURCE IMPLEMENTED / VERIFY; Dec 31):** Local modem Properties now uses the same descriptor-backed decoder/mode/discrete parameter dropdowns as Add Modem; applies one core reconfigure and preserves graph slot/wiring. AF Waterfall Properties now opens an independent clock dialog (Auto / 16 / 44.1 / 48 kHz), no longer the waterfall display; core persists Auto versus fixed and only feeds fixed-rate AF analyzers matching PCM. No silent SRC; no TX changes. `rustyrig-client/v1.2.1-pre` commits `3de3cafc`, `a5ce0271`, `f6083551`, `65a8e5ae`. Source-only; test GTK dialogs, modem switching, AF clock and stereo PCM; builds/CI not run.
- [ ] **UI-MIX-RX-HQ-SPLICE (P2, SOURCE IMPLEMENTED / VERIFY; Dec 31):** Shared patchbay renderer no longer draws fake destination splice dots for multiple PCM producer routes converging on a mixer input, including inactive/live fan-in. Geometry, topology, actual cables and source-side branch markers unaffected. `librustyaxe/v1.2.1-pre` commits `9ad3fcaa`, `f7c3c5f7`. Verify `local.mix.rx.hq` and other sink/mixer input legs in local and remote pages.
- [ ] **UI-LIGHT-CANVAS (P2, SOURCE IMPLEMENTED / VERIFY; Dec 31):** Automatic canvas in GTK Light now uses muted cool gray RGB (.82,.85,.88) rather than inheriting white drawing-area CSS. Local and Remote both use the shared page background painter; explicit custom backgrounds still override it and Dark mode retains its existing background. Shared grid painter detects GTK appearance at paint time and uses subtle dark grid lines on light pages, retaining old dark-grid colors. Added GTK page fixture for automatic/custom color handling. `librustyaxe/v1.2.1-pre` commits `28848097`, `7bc7dbf5`, `df06cd5c`. No builds/CI; check Dark/Light live switch and screenshot/export.
- [ ] **UI-LIGHT-THEME (P2, SOURCE IMPLEMENTED / VERIFY; Dec 31):** Light appearance now uses live GTK theme colors for the main toolbar instead of a hardcoded dark popup. RustyUI GTK renderer chooses a pale enamel block face with readable dark headings/subtitles/details (including pale offline/fault tints), preserving typed socket/cable and status colors; RackBay's physical finish retains its material palette. Floating-panel titlebars use theme fg/bg and install a shared CSS provider once. Commits `rustyrig-client/v1.2.1-pre` `3f9e0cf4`, `89ac010a`, `8170c8d7`, `917c91e9`; `librustyaxe/v1.2.1-pre` `590d8d2a`, `fdccf7d1`, `bb6b7d2f`. Source-only: user GTK Dark/Light switching, icons, contrast, screen scaling, floating/docked panels and dark-mode regressions need verification; no builds/CI run.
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

## 2026-12-30 map Layers picker becomes resizable left sidebar (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `0a53954b`: map Layers picker moves from modal popover to left GtkPaned sidebar alongside map and existing Recent Decodes pane; list scrolls vertically while controls and map remain available for immediate comparison. Sidebar starts open at 335 logical px, min 180.
- `423bfbc0`: sidebar close action; Layers toggle now occupies first toolbar position and stays in sync with canvas right-click Layers menu. Width and visible state persist under `map.layers.sidebar.width` / `map.layers.sidebar.visible`.
- `0ee17f48`, `5edc8db6`: source-level regression guards updated. **User UI/build verification pending**, no build/test/CI run; development stays on `v1.2.1-pre`, `main` retains last validated promotion.

## 2026-12-30 arbitrary map marker placement and symbols (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `cde03395`: persist 6 user-selected saved-marker shapes (pin/dot/star/diamond/flag/cross) with existing marker label/notes/colors and legacy records defaulting to pin.
- `a1dac2eb`: shared saved-marker editor permits name + chosen symbol plus Maidenhead grid center or explicit decimal latitude/longitude, with missing/invalid location validation and retry.
- `13101d14`: right-click canvas **Place Marker…** captures exact clicked coordinates and toolbar **Place Marker** opens identical editor with blank location (no station-grid default). `7e143fec` removes superseded grid-only marker dialog/helper.
- `8c48684b` source-level regression guard added. **No local builds/tests/CI**; GTK UI still requires verification for visual markers, persisted edits and context-menu coverage. No `main` promotion.

## 2026-12-30 map marker hover details and scale-mounted zoom (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `07e5d4d0`: map zoom-out/zoom-in/receiver-locate controls are integrated into lower-left Cairo scale and no longer consume toolbar width. Locate centers a genuinely connected SDR/rig listening marker (selected or Auto), never an unconnected station fallback (`04063a77`), and raises zoom to ≥4 without silently enabling Follow. Hover hit filtering for METAR and quakes matches the displayed layers (`4e9b1baf`); guard updated (`cc9e7eb6`).
- `8229b7d7`, `d06e7dd0`, `614e7bde`: hover summaries for listening SDRs, remote rigs, receiver directory, decoded spots, METAR, POTA, sea temperatures, USGS earthquakes; existing saved markers/weather-symbol tooltips remain. Right-click actions preserved.
- `f9bcc0cb`, `c7951483`: compact normal-DPI GTK toolbar button CSS, scale tooltips, bounded decode excerpts. `d8c9ae0b` / `a4cb14dd` adds source regression checks. GTK behavior still needs verification; no builds/tests/CI, no main promotion.

## 2026-12-30 satellite current/next pass and map edge continuity (IMPLEMENTED / VERIFY)

- `rustyrig-client/v1.2.1-pre` `9ea13ec2`: on-map selected satellite track now separates solid warm amber current orbit from dashed lighter amber next orbit using mean-motion orbital period, preserving same-satellite color identity. Ground tracks unwrap antimeridian continuously and draw period-shifted copies clipped against the map viewport instead of breaking at per-point centering. Geometric horizon footprint stays solid.
- `e2da81c1` adds source/wrap regression guard. Tester to verify at whole-earth zoom, panned zoom, and polar/seam crossings; no build/test/CI or `main` promotion.

## 2026-12-30 graph-aware module lifecycle adapter (IMPLEMENTED / VERIFY)

- `librustyrig-patchbay/v1.2.1-pre` `4e36c6ac`: optional headless `<rrpb/rustyrig.graph.adapter.h>` now has `rrpb_graph_live_block_create()` (create DSP instance before atomically publishing complete socket inventory; rollback instance on graph failure) and `rrpb_graph_live_blocks_handoff()` (check old/new lease pin contracts against graph-owned sockets, then call existing core `rrpb_registry_handoff()` with host PTT/quiescence barrier). The graph retains its stable nodes, pin IDs, wire IDs and resolved wire types; reject schema-changing hot replacements fail closed.
- `f7298cbc` / `ff3bd989` extends opt-in two-SDK regression for true module instance creation, duplicate registration rollback, no-new-generation handoff, missing graph pin refusal, preserved BOOL detector wire identity, and no unnecessary barrier entry. `c8e24501` documents operational contract. Tests added but **not run**.
- **OPEN:** Existing `rustyrig-client/rrclient/audio.blocks.c` continues to own its established utility execution/handoff paths; the optional graph-aware adapter is NOT yet invoked from Local or server graph instance lifecycle. Real host adoption requires exact graph topology ownership, module generation complete-set accounting, and callback-safe graph locks. Specialized multiport/generator/timer/logic migrations remain separate. No automatic PTT behavior change and no `main` promotion.

## 2026-12-30 initially rolled panel blank content regression (IMPLEMENTED / VERIFY)

- Reporter luldangs observed Channel Memories open rolled up, then draw a
  blank body upon unrolling. Shared client `v1.2.1-pre`
  `a0361185` adds a GTK idle scroller+child+frame relayout after
  roll-down, coalesced per panel and safe against destruction, to address
  never-allocated content on first-show-rolled panels.
- `9e4b7c0e` extends `rrclient/tests/gtk_floating_panel.c` with
  first-presentation-rolled TreeView reproduction and asserts data remains
  allocated/mapped after unroll. `049d86ab` updates stale Visibility
  tests to the recent GtkPopover API. Requires tester GTK verification;
  no local builds/tests/CI, no main promotion.

## 2026-12-30 stable module socket IDs and transactional graph adapter (IMPLEMENTED / VERIFY)

- **Persistent identity:** `librustyrig-patchbay/v1.2.1-pre` `c3326189` / `b687adbf` adds a stable, module-local FNV-1a `socket_id` to the lease pin inventory, derived exclusively from the immutable string ID, never pin order, tab location or label. Module loader validation rejects overlong/invalid/duplicate/colliding pin IDs before publication instead of renumbering. Regression guard `f935edd8` and fixed known hash `99358231` cover stable identity; no tests run.
- **Atomic graph admission:** `librustyrig/v1.2.1-pre` `99e6ab9f`, `569fbd44`, `566dfaea` adds `rr_audio_graph_port_register_batch()` for complete validated module inventories: a staging copy of typed ports ensures no partial registrations or wire loss on invalid/duplicate/missing socket declarations. `1948c014` extends the typed graph test for failure rollback and stable pin IDs; not run.
- **Two-SDK bridge (optional, host-neutral):** `librustyrig-patchbay/v1.2.1-pre` `e4ae23d5` and cleanup `db1f58b8` adds `include/rrpb/rustyrig.graph.adapter.h`, which translates a live generation-lease's fixed PCM/CV/BOOL pin descriptions into the shared graph batch API. It explicitly rejects unrepresentable/multi-channel metadata, leaves COS/PTT roles generic when v1 cannot assert them, and requires the graph host to own execution, quiescence and TX authorization. Core rrpb itself never links to librustyrig.
- **Regression route:** `08c697fd` adds a real Beep Buster module→graph registration smoke test; `4a3bcd45` adds opt-in `make test-graph-adapter` only when both SDKs are installed (excluded from default `make test`); `d0ac8dc9` documents the boundary. **No tests/builds/CI run.**
- **OPEN / next:** Still need local/server host adapter invocation during *real* module instance creation, safe rebuild/hot replacement of registered sockets with ID/wire preservation, GTK/TUI view consumption of the resulting typed graph snapshot, a versioned richer module ABI for genuine multi-type masks and authoritative PTT/COS semantics, and explicit type choice on ambiguous wires. Do not auto-activate live TX.

## 2026-12-30 generation-pinned real module pin inventory (IMPLEMENTED / VERIFY)

- **Loadable module integration:** `librustyrig-patchbay/v1.2.1-pre` `6565339e`, `c2c43786` introduce `rrpb_lease_pins()` in the GTK/TUI-neutral rrpb loader. It reads actual leased processor or PCM multiport v1 class socket IDs, directions, channel counts and signal types, returning an accepted-type mask with one concrete type (PCM, NUMBER/CV, BOOL) per declared pin. Returning the full count on short buffers allows caller-owned snapshots; returned names are borrowed only while the module generation lease lives. Descriptor-only blocks correctly return no invented pins. Neither labels nor guessed roles authorize wiring. `b3bc52d0` tightens loader validation of per-class IDs, type codes, channels and duplicates so unusable metadata is rejected before publication.
- **Regression/docs:** `db42991b` extends the patchbay directory scan test with live Beep Buster pin checks, multiport inventory, and short-buffer/descriptor-only cases; `1fda71bc` documents ownership, generation safety, and the v1 semantic-role limitation.
- **OPEN:** The module v1 ABI does not declare a genuine multi-type accepted set or PTT/COS semantic role, so the loader reports only fixed types and a generic role. Do **not** infer COS from `output.cos` or PTT from names. Host adapters still need to translate stable string pin IDs into persistent numeric graph sockets and invoke `rr_audio_graph_port_register_contract()` with explicitly trusted role metadata, plus TUI/GTK preview and server admission. A versioned extended module pin capability API is needed for true multi-type classes. No builds, tests or CI run; `main` unchanged.

## 2026-12-30 local audio graph module socket admission (IMPLEMENTED / VERIFY)

- **Shared module registry:** `librustyrig/v1.2.1-pre` `68a2b438` introduces an optional GTK/TUI-independent `rr_block_pin_provider_t` contract with stable socket ID, accepted types, role, direction, rate and mix policy; built-in and external providers must explicitly implement enumeration/describe before their socket capabilities appear.
- **Local graph authority:** `c7e91796`, `7bca37f0`, `3bd37071`, `da666152` add opt-in `rr_audio_graph_port_register_contract()`, `rr_audio_graph_port_register_accepted()` and `rr_audio_graph_port_connect_typed()`. Typed wire records hold the **resolved concrete type**; legacy fixed sockets still take the ordinary registration/connect path. The accepted mask is included in graph snapshots, module-declared PTT/COS roles are retained and checked, PCM clocks are checked on resolved PCM wires, and fanout dispatches only actual wire types. This graph currently supports polymorphism over its existing BOOL/NUMBER/PCM/SERIAL/SPECTRUM/STRING/IQ/REAL lanes; MIDI and MESSAGE are NOT implicitly accepted by the mask (MESSAGE remains a distinct fixed lane). No hardware PTT authorization is inferred.
- **Snapshot replay:** `167405d8` preserves masks, concrete wire type and fail-closed validation during atomic namespaced graph imports; `tests/audio_graph_pin_contract.c` `b2c0bdf6`, `76c7a6e9` covers local fanout, explicit ambiguity rejection, snapshot restore, invalid module declarations and COS→PTT refusal. `bded5507` adds `make test-graph-pin-contract` to `check test` dependencies. **Tests added but not executed.**
- **Remaining:** No live module publisher is yet switched to this new optional pin provider, nor have GTK/TUI or remote graph adapters been taught to display/select a polymorphic signal during interactive drops. Type-neutral UI must not fabricate a default PCM route; use an explicit type picker when an intersection is ambiguous and keep switch blocks instance-locked to one type. Compile/link and regression tests, live GTK/TUI parity, server permission policy and module hot-reload lifecycle still require verification. Main unchanged.

## 2026-12-30 headless multi-type port contract and TUI-ready UI projection (IMPLEMENTED / VERIFY)

- **CORE / architecture:** `librustyaxe/v1.2.1-pre` `c037479a` introduces `rr_signal_port_contract_t` in `rustyscript/signal.gate.h`: explicit `accepted_types` bitset for a provider's ANY socket, fixed-type pin validation, directed per-wire resolution, rejection of ambiguous intersections without an explicit concrete choice, no ANY runtime payloads, and mismatch rejection for PTT/COS specialized roles. This adds an opt-in headless contract; **existing graph authorities do not yet publish/consume these masks**, and hardware PTT remains backend-authorized. Regression cases `b2a825d8` added, not run.
- **Shared UI contract, TUI first-class:** `5486e152` adds `librustyui/patchbay.pin.h` as a plain-C `[PCM|MIDI]`-style caption adapter that consumes the exact same headless contract; no GTK/curses dependencies. `fc5dc830` prevents partial captions on undersized buffers; `a98d7e65`, `5a6869ce` add viewport-test TU assertions, not executed.
- **GTK as pure view:** `dcc4f466` appends optional `accepted_types` projection to shared `rr_gtk_graph_port_t`; `3aa1764a` draws an orange connector *rim* only for >1 explicitly advertised types in both rackbay and normal faceplates, without touching hit target or wire permission. The existing amber SPARE is separate from orange BYPASS. Client documentation `bc7d29ac`.
- **NEXT / OPEN:** Runtime providers (module/IC/Remote Trunk/local graph) must declare supported type sets, wire model stores a concrete resolved type per connection, client/server/TUI use shared admission and control role enforcement; switches still enforce one data type per instance; tests must cover both directions/zoom/detach and fail-closed PTT. Existing fixed descriptors should **not** be made orange without genuine multi-type support. No builds, tests or CI run. Keep `main` unchanged.

## 2026-12-30 pin typing, hit testing and negotiable colors (IMPLEMENTED / VERIFY)

- **PB-09 / type-neutral paired trunks:** A paired-trunk SPARE is explicitly `type=ANY (0)` and direction UNBOUND in the shared RustyScript/RustyUI graph; first valid attachment negotiates a concrete type per circuit. A second, incompatible opposite-end attachment is rejected, and a fully detached circuit returns to neutral. Core regression `librustyaxe/v1.2.1-pre` `307b99e6` now also checks retyping a reused circuit (IQ to serial), rejection of a wrong peer type, and spare reset. True provider-declared `RR_SIGNAL_ANY` is different: it resolves per cable, not per paired circuit; source test `8fe342ef` checks independent MIDI/PCM resolution, rejecting ANY→ANY and reversed wiring.
- **PB-09 / shared visual and hit geometry:** Existing shared `librustyui/gtk.patchbay.render-impl.h` already draws amber double-ring SPARE sockets; do not duplicate this in host clients. `rustyrig-client/v1.2.1-pre` `1ad7860b` and `0cbbc13a` use the shared zoom-aware pin hit radius, nearest-match policy, and a required declaration; `e0d6e0a4` removed the redundant client-side orange painter. `384578c4` adds hover explanation; `a2304147` documents SPARE amber ring vs preexisting orange bypass.
- **PB-09 / typed presentation correctness:** `librustyaxe/v1.2.1-pre` `5a0b0dff` maps typed MESSAGE trunk ports to MESSAGE rather than the numeric/CV fallback; GTK renderer assertions `4a779323` and `758f8788` cover that and ensure a neutral spare is not treated as an ordinary type-compatible target by the generic suggestion routine. The actual trunk attach authority remains `rrui_trunk_attach_terminal()`, never color or hit proximity.
- **Remaining audit (OPEN):** A general advertised *accepted-type set* for non-trunk polymorphic module pins is not in `rr_gtk_graph_port_t`; adapters still expose single signal types (and MIDI is currently rendered conservatively as SERIAL). Do not paint those pins orange or claim an executable multi-type route without a matching provider/host schema, independent per-cable resolved types, admission and executor checks. Need shared API design, local/server parity, PTT/COS role policy, typed wire hinting, and GTK/TUI smoke tests. **No builds, CI or runtime tests run; all above IMPLEMENTED / VERIFY, not DONE.**

## 2026-12-30 detector persisted-wire alignment (IMPLEMENTED / VERIFY)

- **PB-02 / PB-09:** Following typed DETECT/COS reverse wiring, the client source-position helper still drew saved Boolean detector wires at a fixed approximate ordinate (108) even where `routing_utility_ports()` dynamically spaced a detector's outputs. `rustyrig-client/v1.2.1-pre` `f1eb1da4` now resolves the live Boolean socket descriptor and its exact graph coordinates for both tone detector (`Y`) and speech/squelch detector (`V`) sources. Legacy non-detector `F` behavior is untouched. Expanded non-running source guard in `574744ab`. Neither UI execution nor backend DSP changed. Manual verification: reverse/forward DETECT/COS → gate, move/zoom, redraw/reopen, non-Boolean rejection. No build/CI/tests executed.

## 2026-12-30 DETECT → logic reverse-wiring follow-up (IMPLEMENTED / VERIFY)

- **PB-09 / PB-02:** A remaining reverse-wiring path in `rustyrig-client/rrclient/gtk/gtk.audio-routing.c` accepted `proc.utility.*` using an approximate output coordinate instead of checking that the selected descriptor was actually Boolean. The output-first DETECT/COS → logic-gate path and separate logic canvas callback were already type-aware. Client `v1.2.1-pre` `1a9e0d36` makes reverse selection go through `routing_detector_boolean_hit()` with the exact socket position and excludes generic utility outputs; modem PTT remains separate. `0660999d` adds a non-running source guard covering both gestures. No backend gate logic or TX permission was changed. **IMPLEMENTED / VERIFY**: user should test reverse and forward drags from speech DETECT and squelch COS into AND/OR, confirm non-Boolean utility outputs refuse those pins, move/zoom and save/restart. No builds/CI executed.

## 2026-12-30 floating-widget / timer face audit (IMPLEMENTED / VERIFY)

- **PB-09 / timer face labels (partial):** `rustyrig-client/v1.2.1-pre` `3201d5a9` removes a second hard-coded OUT label when timer output may actually be a typed EVENT socket. `8a6b923d` removes duplicate solar OUT/DUSK/DAWN names, leaving the shared named-port painter responsible for captions and retaining per-pin runtime indicators. No timer scheduling, codec, UI properties or graph contracts changed. Needs GTK rendering and HiDPI smoke test; no builds/CI/tests performed.
- **PB-09 / floating-widget audit:** Shared `gtk.floating-panel.c` already exposes graph navigation from chrome context menus and Settings when an identity/callback exists; client callbacks were found for voltmeter displays, ON AIR indicator, compact controls, Beep Buster notch views and sign panels. AF waterfall uses its own `gtk.spectrum.c` context-menu navigation. No broad callback rewrite was warranted. Remaining graph-backed widgets, detached windows, actual focus/navigation and high-DPI rendering require tester confirmation.
- **PB-09 / logic gates:** `gtk.audio-routing.c` already resolves typed Boolean DETECT/COS output descriptors instead of assuming a fixed socket ordinal; this source inspection does not verify actual live wiring. Keep the DETECT-to-gate acceptance test open.

## 2026-12-30 subscribed graph RPC diagnostics and IC audit (IMPLEMENTED / VERIFY)

- **B13 / PB-08 (partial):** `rustyrig-rrserver/v1.2.1-pre` `dc7d4427` adds six aggregate RPC metrics to the existing subscription-driven `status-media` frame as `rpc_stats_v1`; `rustyrig-client/v1.2.1-pre` `4c11637d`, `e3d18b1d` show the bounded, expiring server-wide totals in RPC Client graph details, explicitly warning that enqueue does not imply delivery. No new polling. Per-block correlation display/telemetry remain open. Neither GTK nor rrserver was compiled/tested here.
- **C03 / PB-08 (partial):** Client `1cfa8487` now decodes and presents the server's `invalid` peer audio-profile status distinctly. No media activation is claimed.
- **A03 / A08 / PB-04 (audit / regression only):** `librustyrig/src/compound.graph.c` serializes stable placement IDs, saved public pin IDs, order and external wires, and prevents removing pins still in use. `librustyrig/v1.2.1-pre` `7a5d5a60` adds a saved/reloaded IC identity, interface and external cable regression. No schema change and no test execution. GTK persistent graph round-trip and multiple independent live workers remain unverified.

## 2026-12-30 RPC accounting follow-up (IMPLEMENTED / VERIFY)

- **B13 / NET-03:** `rustyrig-rrserver/v1.2.1-pre` now counts failed graph RPC enqueues separately as `outbound_send_failed` in existing `rrserver_rpc_stats_t` (`f679b0b6`, `95a43086`, `160a853e`). A pending correlation is removed before the existing `routing.server.rpc.failed` event fires. Ordinary cancellation is not counted as failed sending. This is aggregate control-thread telemetry only: **not yet exposed in a per-block UI**, and there is no claim of delivered/acknowledged requests. No build/tests/CI run; runtime and diagnostic surface remain OPEN.
- **PB-08 / C03 (partial):** Server peer-status batch no longer silently drops a paired trunk with malformed saved audio: it reports `invalid` without allowing it to appear PCM-compatible (`rustyrig-rrserver:v1.2.1-pre` `b112772b`). Updated the status API comment to distinguish authenticated MESSAGE-probe connectivity from any future streaming media (`4c82f202`). Not runtime-verified; media start, reconnect and per-peer byte/drop metrics still missing.
- **RPC regression assertions:** Added source test cases for failed-send count versus normal cancellation and expiry (`rustyrig-rrserver:v1.2.1-pre` `9c2dbb87`), not executed.
- **Tracker hygiene:** Renamed duplicate SSTV UI backlog identifier to `RAD-SSTV-UI`, preserving `RAD-05` for shared fwdsp/audio, and separated the accidentally joined `UI-CHANNEL-ROLL`/`RAD-04` entries.

## 2026-12-30 source reconciliation (IMPLEMENTED / VERIFY, not DONE)

- **PB-06 / UI-PANEL-VIEWS:** Client floating panel per-view visibility and bulk
  Panel Visibility picker are implemented on the client prerelease branch.
  Actions preserve remembered per-view preferences and offer Show here / Show
  only here. Compact menu label, GLib callback warning cleanup, and selection
  counter were also committed. Relevant commits:
  `d9c11ebb`, `7a06d31c`, `b9b63b85`, `ee625fa1`, `e92f03b4`.
  Runtime review of roll, dock, minimize and tab persistence remains open.
- **PB-09 / PB-06:** Voltage meters and graph-backed AF waterfalls now offer
  Show in graph (`814936d4`, `8e068625`). Timer properties section visibility
  protected against MDI show-all (`f1b020dc`); timer block faces display
  active interval/daily/solar/output configuration (`f094c07e`, `87a12d82`)
  and the solar summary is compacted to avoid line truncation
  (`87ea86d2`). **Needs GTK build and visual verification.**
- **MAP-04 / MAP-03:** Keyless NASA EONET has separate opt-in wildfire,
  volcano, severe storm, flood, landslide and Other categories using a shared
  bounded feed/cache, geographic Point markers and source observation times.
  Recent commits: `2da0a027`, `e37243c7`, `501dcf28`, `ab4a0f69`.
  Existing POTA and station-specific PSK Reporter adapters are reflected in
  the catalog (`2e8e5cf4`); this is not a claim of validated live service.
  foF2/MUF, GloTEC, lightning, repeaters, external APRS-IS and SOTA remain
  pending. No assistant build/CI was run.
- **PB-02 investigation:** Multiway switch ports already share
  `routing_switch_outlet_row` with their face height and hit-test geometry.
  Phantom junctions, spare-pin diagonals and cable anomalies still need
  reproducible snapshots/tester verification; **do not mark fixed solely
  because the geometry was reviewed**. The static regression
  `test_patchbay_switch_photo.sh` was updated to assert the current packed
  spare-row and shared face-height contract instead of retired fixed-row
  assumptions (`e3c12f9d`); test execution remains pending.
- **REL-06:** User explicitly fast-forwarded `rustyrig-client/main`
  to `f1b020dc` from `v1.2.1-pre` after a 148-commit ahead-only check.
  Subsequent NASA and timer-face polishing remains on `v1.2.1-pre`.
  No source-wide branch synchronization is implied.

- **PB-07 (2026-12-30 typed-page Add/LV2 cleanup):** Existing Local/Remote typed-page
  select/move implementation and source regression guards were inspected,
  not rewritten. LV2 plugin browser now uses a smaller MDI-friendly initial
  size and scrolled content minimum, disables Add until a row is selected,
  and supports row double-click to submit. Commits `36e9e743`,
  source guard `7fcb04ae` in client `v1.2.1-pre`.
  **Implemented / verify:** no compiler, GTK, CI or runtime test executed.
  Server/worker native plugin discovery and actual IC execution are
  separate open tasks.

- **PB-08 / Remote Trunk PCM control-plane visibility (2026-12-30):**
  Reviewed existing `librustyrig/src/message.audio.c` profile offer,
  strict codec/rate/channel validation and `rustyrig-rrserver/rrserver/message.routes.c`
  reciprocal authenticated MESSAGE probe. Client Remote Routing now
  displays *requested* media profile, exact nominal raw PCM bandwidth
  (including 44.1 kHz fractions), inactive/off and invalid-profile states,
  but explicitly does **not** claim media workers are running. Commits
  `rustyrig-client/v1.2.1-pre` `f4d4601a`, `5d2d47cc`;
  source guard `178756c6`; recovery checklist `0db41d35`.
  **IMPLEMENTED / VERIFY**, no assistant build/test/CI.
  The next actual transport step requires authenticated negotiated stream
  session ownership, bounded PCM send/receive buffers, fwdsp codec/PCM
  path, rollback and PTT authorization checks on two hosts. Peer probes
  are NOT media transport.

- **PB-08 / reciprocal PCM media admission (2026-12-30):**
  `rustyrig-rrserver/v1.2.1-pre` introduced an explicit fail-closed
  media-start *candidate* check, requiring configured MESSAGE trunks,
  a validated non-off audio profile, a fresh authenticated exact-peer
  nonce-bound probe, current routing generation, live mesh route,
  locally wired PCM direction and the opposite graph-wired peer lane.
  Commits `1c263bc6`, `d38c9a1a`, `668f9edd`, `62ee1ccb`.
  Probe now carries canonical audio offer + 0–3 PCM lane mask;
  client displays distinct peer-unwired state (`cbc78e07`).
  Guards `rrserver:b2c8f343` and `client:496ff916`; server contract
  `doc/remote-trunk-pcm-admission.md`. Both peer servers must update;
  old probes fail closed for PCM. **IMPLEMENTED / VERIFY**, no builds,
  tests, CI, media workers, actual PCM frame transport or TX grants.
  Next: binding real binary media sessions to this gate, fwdsp lifecycle,
  buffering/backpressure, revalidation/stop and two-host hardware testing.

- **PB-03 + PB-01/02 (2026-12-30 native-rate audit):**
  Beep Buster transparent bypass no longer assumes 16 kHz mono: exact
  native 16/44.1/48 kHz mono inputs can pass unchanged, preserving
  PCM frames/clock without a hidden resampler (`rustyrig-client`
  `6bd6cf25`, guard `78da3cf3`). The 8-to-1 Input Switch no longer
  routes mismatched-rate sources through the mixer's implicit FIR path;
  cables remain saved but dormant until AUTO retunes or an explicit
  resampler is placed (`637a2e0e`, guard `7c2cdb18`; UI explanation
  `1db0c5a3`). Native switch module already supports 16/44.1/48 kHz
  and typed fan-out; no claim that live output-switch/modem fan-out
  regressions were fixed. **IMPLEMENTED / VERIFY**: tester should
  exercise 44.1/48k bypass, CV-selected input switch, dashed-red
  mismatch wires, two-output L/R mixer links, modem destinations,
  module reload while active and TX interlock. No assistant build/test/CI.

- **PB-02/PB-03 output switch + modem pin review (2026-12-30):**
  Fixed a typed-port fast path that returned the *pointer* instead of
  socket center when snapping numbered switch outlets to RX mixer L/R
  or modem PCM ports (`rustyrig-client:v1.2.1-pre` `a80de291`).
  The GTK rate-invalid check now includes 8→1 Input Switch wiring
  (`ba89af29`) and explicitly marks only the incompatible numbered
  Output Switch → LQ/HQ RX mixer link inactive (`80f7411b`), not
  its valid sibling fan-out links. Static checks `036c1435`,
  `d07b81ba`; recovery checklist `09bbdc27`.
  **IMPLEMENTED / VERIFY**: inspect 16/44.1/48 kHz cable rendering,
  reverse drags, L+R fan-out, multiple consumers, and modem switching
  on real GTK/client builds. No build, tests or CI executed.

## Next bundled work packages

1. **BUILD / PACKAGING:** REL-01 + PKG-01/02 + EARLY-07/08: next tester build error, Arch/TUI coexistence, link/headers, developer in-tree run and dependency graph.
2. **GRAPH / SWITCHES:** PB-01/02/03 + PB-05/06: switches, spare pins, AUTO rates, click-to-place, wire callouts.
3. **MODULE RECOVERY:** REL-02/03 + RAD-03 + PB-07: missing modules, modem workers after reinstall, LV2 discovery.
4. **MESH / REMOTE:** REL-04 + NET-01/02/03/04 + PB-08: signed/sealed messages, remote config privacy, RPC status, optional full-profile cleanup.
5. **MAP:** MAP-01–06: SDR markers, distance/measurement and layers/cache/source-adapter UX.
6. **PLATFORMS:** PKG-05 + UI-01/03 + HW-02: portability, installer, MIDI devices and HiDPI.

## Update log

- **2026-12-29 (GStreamer/LV2 typed-page select and move):** User reported rendered blocks on typed GStreamer and native LV2 pages cannot be selected or moved. Both editors painted typed IC nodes from compound catalogs but ordinary pointer handlers only hit tested PCM/logic snapshot nodes. Implemented shared catalog hit-testing, position update, and selection highlight in `rustyrig-client/v1.2.1-pre:rrclient/gtk/gtk.typed-factory.menu.h` (`7dd30aa1`, `62b40996`, `c0b3af85`). Wired local press/motion/release to saved IC positions (`b85efe78`, `a11b5ea2`, `b71e8777`, `7d923cfd`) and Remote draft edits with edit-lock / Apply semantics (`d784b3a0`, `9f13890f`, `899b5427`). Added non-running source regression guard `test_typed_page_drag.py` (`707f7660`) and docs (`4cef163b`). **Awaiting user compilation and runtime check;** no assistant build/CI.
- **2026-12-29 (GStreamer Add > LV2 recovery):** User reported no `Add > LV2` on actual typed GStreamer graph pages, despite an LV2 entry in the retired compound workbench. Fixed the **shared Local/Remote typed-page Add palette** in `rustyrig-client/v1.2.1-pre:rrclient/gtk/gtk.typed-factory.menu.h` (`cbf2e7a3`): include GStreamer-wrapped LV2 factories in GStreamer page scans; present separate `Add > LV2 > Browse / Search Effects...` alongside `Add > GStreamer`, use actual catalog, and accept `lv2` provider into GStreamer page definitions without changing native LV2 pages. Added source-contract regression `test_typed_gst_lv2_menu.py` (`2cabbb1a`) and documentation (`82fc54de`). **Not compiled or user verified;** source branch only, no CI/build.
- **2026-12-29 (operator-requested `main` promotion):** After manual build progress and explicit request to sync, fast-forwarded source repositories `librustyaxe` (`0848570f`), `librustyrig` (`a0976df7`), `rustyrig-rrserver` (`10099f94`), and `rustyrig-client` (`3db8ab2c`) from `v1.2.1-pre` to `main` using non-force, expected-head-lease updates. Verified `main` and `v1.2.1-pre` are identical across all ten selected first-party source repositories afterward. `rrpk` remains on `master`; no assistant builds/tests/CI. This is a branch promotion, **not** full release/test verification.
- **2026-12-29 (follow-up native LV2 build fix):** Tester still hit `rustyscript/signal.gate.h` missing despite `pkg-config --cflags librustyscript`. Verified producer `librustyaxe/v1.2.1-pre` `rustyscript/GNUmakefile` installs `signal.gate.h` under `/usr/include/librustyscript/`, and `debian/librustyscript-dev.install` confirms `usr/include/librustyscript/*.h`. Fixed all three prerelease consumers to `<librustyscript/signal.gate.h>`: `librustyrig/lv2dsp/rrlv2dsp.c` `faf5c7d2`, `librustyrig/libfwdspmgr/lv2.recipe.h` `25d076cc`, `rustyrig-client/rrclient/ic.runtime.c` `98b49c15`. No extra dependency or branch switch; **awaiting user's rebuild**.
- **2026-12-29 (native LV2 build fix from tester):** User's Debian build failed compiling `rrlv2dsp` because the native worker included the manager's `rrconn_t`-dependent header and transitively included `rustyscript/signal.gate.h` without its pkg-config flags. `librustyrig/v1.2.1-pre`: isolated fixed-size child protocol `libfwdspmgr/fwdsp-child-protocol.h` and LV2 worker limits `libfwdspmgr/lv2-worker-limits.h`; worker no longer includes supervisor or graph compiler; recipe compiler uses shared limits; `rrlv2dsp` Makefile compiles with `librustyscript` cflags and tracks real prerequisites. Commits `a7d67dec`, `345e5bb0`, `345d072f`, `c98657a6`, `2a519ce6`, `8804b62d`, `a975fc04`. **Awaiting user's next build**, no CI/tests started by assistant.
- **2026-12-29 (native LV2 build selection):** `rrpk/master` adds default-enabled `RRPK_CFG_LV2DSP` in menuconfig and plain-text wizard, independent of currently-required `FWDSP`; stores flag in config and build signature, toggles `pkg.rustyrig.no-lv2` Debian profile, propagates to source/RPM builds and conditional Fedora/Homebrew Lilv dependencies. `librustyrig/v1.2.1-pre` uses explicit `WITH_LV2DSP` instead of installed-SDK autodetection; Debian Lilv/LV2 Build-Depends are profile-restricted, the worker moves from `rustyrig-fwdsp` to separate optional `rustyrig-lv2dsp` package; manager logs absence without destroying existing IC definitions. `rrpk` menuconfig and package-boundary tests updated; docs in README. **Changes unbuilt and untested; not release-verified.** Disabling the option does not uninstall an already installed package or alter graph schema/INSIDE wiring. Fedora and Homebrew path changes still require user verification; Windows native LV2 execution not claimed.
- **2026-12-29 (Friday preview LV2 execution hardening):** Target **Friday 2027-01-01** preview; new `PREVIEW-RELEASE-GATE-2027-01-01.md` (`33722220`) defines build, runtime, safety and release checks. `librustyrig/v1.2.1-pre`: typed worker→supervisor auxiliary frame contract `8812da2a`, callback API `c5b42884`, frame dispatch `a22b36bd`, native CV/MIDI emitter `2bb9aefc`, aux validation `08072eab`, held CV repeat `9311a480`, instrument/no-audio-IN recipe `557e818d`, monotonic self-clock `834c1990`, instrument test `d2f8df01`, options/bounded block `daa2a519`, native port discovery `3c733589`, scalar CV/ControlPort support `f8a74f15`, typed output test `4372c1e4`/`e7590f2d`, docs `509023d1`. `rustyrig-client/v1.2.1-pre`: parent IC→IC CV/MIDI via INSIDE `0110fbe9`/`d306227c`, event map precompute `8e284b19`, cycle guard `0a184e36`, strict public PCM pin check `7b7d0c2a`, GTK installed plugin picker `299bdb84`, instrument placement `edc4e4fd`, automatic native port discovery `ef2b309e`, docs `be3aece4`. **NO builds, runtime tests, CI, or packaging executed**. These features remain implemented-unverified, with unsupported generic non-LV2 wire execution and server host pending.
- **2026-12-29 (type-neutral IC INSIDE routing, native LV2 v4):** User explicitly clarifies **all supported signal types may be wired within LV2/GStreamer/specialized pages; only the single INSIDE connector publishes them across the page boundary, and each placed IC has isolated execution/state**. `librustyrig/v1.2.1-pre`: `e3f0104d`, `353c2d9d`, `ea853825` add `lv2v4` versioned typed PCM/CV/MIDI edges with named pins and topological ordering; `346b8bac`, `ebc6a608`, `6580e818`, `b2076198`, `890790c8` implement within-process CV and MIDI links, Atom output handling and exact symbol validation; `9eb57671`, `50cc1964`, `e50e04c8` update supervisor recipe and strict port-directed MIDI control; `89fbf003`, `39d49d45` strengthen INSIDE-only type boundary and non-PCM fan-in regressions; `550f1627` shared worker contract. `rustyrig-client/v1.2.1-pre`: `e9ab9c7c`, `9ac4051a`, `401055e0`, `37a61215`, `60bdc7de`, `bbe5ebd5` broaden GTK typed pin editing, native Atom pin symbols, port-directed public MIDI dispatch, doc. **NO BUILD/TEST/CI RUN**. Backend reality: only PCM and private CV/MIDI are executable by native LV2 at present. Public auxiliary outputs via INSIDE, non-LV2 types' runtime adapters, synth-only graphs, full stereo, remote/server and sample-accurate MIDI remain OPEN; do not represent generic graph typing as fully executable.
- **2026-12-29 (live local CV/MIDI graph wiring):** `rustyrig-client/v1.2.1-pre` `14dcc088`, `d54085b2`, `897a8917`, `f2944675`, `c2e1ef5a`, `9f5a4773`, `d1ce6632`, `eef8a9e9`, `305b4f2f`, `56a726ab`: local graph reconciler now inventories typed saved `rr-core:number` / `rr-core:midi` outputs wired to *published native LV2 IC* input pins, gated by per-placement worker. Existing core numeric poll forwards changed CV; normalized MIDI backend events routed to explicitly wired IC in native short-message format; GTK Add→Routing includes numeric and MIDI graph source declarations; disconnect neutralizes CV/notes, plus MIDI device detach All Notes Off; documented exact workflow. `librustyrig/v1.2.1-pre` `277ed853` tests typed graph wire mismatch and explicit CV/MIDI routing; `35e25d0e` fixes recipe test cflags. **Source-only and unverified: no compilation/tests/CI**. Remaining: full graph-mediated CV/MIDI between native effects, true sample-accurate CV/Atom timestamps, MIDI output, synth without PCM input, remote/server execution, and real hardware/audio verification.
- **2026-12-29 (native LV2 branching + CV/MIDI foundations):** `librustyrig/v1.2.1-pre` `199c4c0e`, `f377bee3`, `fd374f31`, `74040a57`, `5c448672`, `13d603df`, `5a6d1909`, `211cf6b0`, `d92beb81`, `d68519f6`, `d41080a7`, `a91b9c77`, `c2baa459`, `67800d37`: lv2v3 graph recipe with topological PCM fanout and opt-in joins, 16 nodes/64 edges, bounded float CVPort inputs and Atom MIDI input events, dynamic URID map, typed supervisor controls, strict MIDI short-message validation, tests/docs. `librustyaxe/v1.2.1-pre` `df9023cd`, `e468bd45`, `fe6b47ab`, `0848570f`: distinct MIDI signal type 9 (not SERIAL or MESSAGE), tests and renderer mapping. `rustyrig-client/v1.2.1-pre` `a15c24c6`, `de80d3b8`, `5cc73feb`, `afdf7357`, `9abeac59`, `5d1a46b1`: public IC CV/MIDI reactor dispatch, typed pin editing, input mix controls, docs. `librustyrig` `245dd2cf`/`d9fe59e7` and `librustyaxe` `fe6b47ab`/`0848570f` explicitly restore header/source pairs after erroneous swapped-file writes; verified correct. **No build/CI/test executed**. Remaining: wire live CV/MIDI graph sources into host dispatcher, audio-rate CV edges, MIDI timestamps and Atom outputs, synths with no audio input, server execution, multi-output/stereo, state/rollback.
- **2026-12-29 (native LV2 serial chains):** `librustyrig/v1.2.1-pre` `3aac59f4` (pure graph-to-`lv2v2` compiler with actual wire ordering, one public PCM input/output, single 16/44.1/48 kHz clock, explicit per-effect ports, cycle/branch/disconnection rejection, max 16 effects and bounded recipe); `c27dd43f` (one Lilv subprocess runs multiple float audio effects in order, control IDs remain individual nodes), `8fbdc525`, `df62c569`, `71c08544` (regression and supervisor v2 contract), `4991171c` docs. `rustyrig-client/v1.2.1-pre` `45ebd5b3` docs. No builds/CI/test execution; **multi-effect runtime remains unverified**. Next: user build/`make test`, actual Lilv multi-effect PCM smoke, control changes per individual effect, branch/tap/stereo/Atom support and server activation.
- **2026-12-29 (execution-domain cleanup and shared adapter):** `librustyrig/v1.2.1-pre` `4b923f2c`, `fe9b1ab0`, `6a67a79c`, `e6975843` remove obsolete Gst compilation of native LV2 pages (Gst pages can still use Gst-wrapped LV2 factories); `63ed3184`, `cd95c478` reuse one IC worker start/ready/PCM/property/stop adapter for both `fwdsp` and `rrlv2dsp` with mocked native LV2 coverage. `rustyrig-client/v1.2.1-pre` `93174fde` fixes UI domain wording. **No builds/tests/CI run**. Native LV2 is first-stage one mono effect/process; keep broader chain/Atom/multichannel and server integration open.
- **2026-12-29 (native LV2 execution split):** User explicitly selects **separate LV2 pages** with isolated **`rrlv2dsp`**, while preserving GStreamer pages/fwdsp. No backwards-compatibility burden for prerelease APIs. `librustyrig/v1.2.1-pre`: `libfwdspmgr/lv2.recipe.h` validates canonical LV2 URI and fixed mono PCM contract; `lv2dsp/rrlv2dsp.c` adds initial native Lilv mono host, S16LE framed audio, fd3 numeric controls, worker READY/FAIL, `--list`; shared `fwdsp-mgr` selects executable and process mode, package `rustyrig-fwdsp` ships sibling binary with liblilv build dependency, pure `test-lv2-recipe` wired to `make test`; `doc/worker-subprocess-interfaces.md` documents fwdsp/LV2 DSP, modem fd0/1/3/4/5 and backend executor. `rustyrig-client/v1.2.1-pre` `c2344228`, `c4d00f2f`, `cb2de3c1`: choose dedicated LV2 subprocess for LV2 pages, support canonical URI and explicit clock in GTK workbench, docs. **SOURCE ONLY / not built, not tested.** LV2 v1 supports one mono plugin/process and scalar control ports; multi-plugin IC chains, Atom/MIDI/stereo, automatic native LV2 UI discovery, Windows, remote/server runtime, and hot swap require further work. No CI/build/package run.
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

- 2026-12-30: Remote Trunk PCM C01 source audit on `rustyrig-rrserver`
  `work/remote-trunk-pcm-20261230` (`5a9d4bf1`) and matching
  `rustyrig-client` checklist update (`21fbd9c6`). Confirmed the
  reciprocal nonce-bound probe and short-lived graph admission API exist,
  but no trunk media session is connected to existing rig/VFO fwdsp workers.
  Existing inter-server room/client media relay uses fragmented base64
  dictionary messages and is not the right PCM data plane. Next: design and
  implement a dedicated authenticated binary mesh media lane with
  generation-bound session identity, independent LQ/HQ streams, bounded
  queues and safe teardown. No runtime code, build or CI changed.

- 2026-12-30 follow-up: transport substrate review refined the Remote Trunk
  design. `librustyaxe/transport.h` and native WSS already expose binary
  message send/receive; rrserver's authenticated mesh adapter currently
  handles text only and `rrserver_links_send()` has no binary counterpart.
  Therefore extend the existing authenticated mesh link with negotiated,
  identity/session-bound binary dispatch and forwarding rather than adding
  another socket or routing PCM through JSON/base64. Server design note:
  `rustyrig-rrserver` `c84f25c7`; checklist refinement:
  `rustyrig-client` `cf4202e1`. No runtime behavior changed.

- 2026-12-31: Follow-up patchbay rendering fixes on `v1.2.1-pre`:
  `rustyrig-client` `1ed194f7` distinguishes an offline `local.sdr.*` source
  from a missing runtime provider, retaining its saved faceplate/wires as
  INACTIVE during restart. `librustyaxe` `f2cd6e0c` keeps the first/last
  lead at an explicit splice junction square (no rounded bend at the splice);
  renderer regression `1cbd376a` checks both branch departure and arrival.
  Client checklist `4edc3a73`. No build/test/CI run; pending operator verification.
  Follow-up `librustyaxe` `ca99cf62` forces actual fanout/fanin splice routes to orthogonal geometry even when ordinary wires are configured Curved; non-splice wires keep their preference. Client checklist `a7553f77`.

- 2026-12-31: Listening-path map annotation decluttering on `rustyrig-client/v1.2.1-pre`: `1a7d88e8` + `e88dd1d3` score distance/bearing caption placement against receiver-hub density and previously drawn sampled great-circle path segments, favoring the less cluttered end of each path. Existing label collision/spot endpoint/map-edge avoidance remains; captions can be omitted if both ends are crowded. Checklist `e16ab1ca`. No build/test/CI run; pending visual verification.

- 2026-12-31: Event-bus profiling durations in `librustyaxe/v1.2.1-pre` now display decimal milliseconds rather than microseconds: average/max inline callback time, average/max deferred callback time, and average/max queue wait use `%.3fms` (`5a692e25`). Regression `9df0039b` asserts profiler output uses `ms` and no longer emits `us`. Internal counters remain in microseconds for precision. No builds/tests/CI run.

- 2026-12-31: Remote Trunk PCM C01 audit is now checked off and C04 graph-pin contract is covered. Shared `librustyrig` model already exposes profile-gated PCM IN/OUT L/R pins and validates exact endpoint signal/clock compatibility; server-routing UI renders mono/stereo pins and saved wires. Added LQ mono, HQ stereo, TX/RX and wrong-clock regression cases (`librustyrig/v1.2.1-pre` `9bb792cc`) and client UI contract guard (`rustyrig-client/v1.2.1-pre` `ffcca8a5`); checklist `2632795d`. This is graph representation/validation only, not a live media transport. No build/test/CI run. Next C05/C06 profile negotiation and independent LQ/HQ stream contract, then actual binary session transport.

- 2026-12-31 follow-up: Remote Trunk C05 codec/native-PCM negotiation and bandwidth presentation audited complete (`rustyrig-client/v1.2.1-pre` checklist `b7ecc6aa`). Existing nonce-bound probe exchanges canonical codec/rate/channel offers and reports compatibility/mismatch/unwired; PCM bandwidth is calculated from rate × channels × 16 bits, compressed bitrate is explicitly unknown until measured. Existing regression coverage is in `librustyrig/tests/message.audio.c` and `rustyrig-client/rrclient/tests/test_remote_trunk_media_face.py`. Requested caps are not active media. No build/test/CI run.

- 2026-12-31: Remote Trunk C02/C03 audited complete (`rustyrig-client/v1.2.1-pre` checklist `06dedfdd`): pair addon persists peer UUID/endpoint; UI resolves display hostname only from authenticated mesh inventory and distinguishes MESSAGE connectivity from audio negotiation/media-inactive states. Together with C01/C04/C05, these control-plane and graph-pin tasks are complete/verify; live media transport remains absent.

- 2026-12-31: Remote Trunk C06 schema audit: current pair stores only one `audio=CODEC,RATE,CHANNELS` profile, so it cannot run independent simultaneous LQ/HQ lanes. Design note `rustyrig-rrserver` `d08fcc9e` specifies independent optional lane profiles/clocks/session IDs/sequences/queues/telemetry and lane-qualified reciprocal direction negotiation; checklist `rustyrig-client` `6cbbe4e2`. C06 remains open pending schema implementation. No runtime behavior/build/test/CI changed.

- 2026-12-31: Fixed patchbay graph face issues from tester screenshots on source `v1.2.1-pre`: room-owned `room.audio.*` and `room.ptt.*` providers now show INACTIVE before joining rather than MISSING; UI sound source blocks suppress unnecessary PCM diagnostic footer and keep paint/hit/layout heights aligned; NOT/logic gates label their independent whole-stream passthrough sockets PCM IN/OUT instead of ambiguous DATA IN/OUT. Shared renderer gives stale faces a clearer red tint and reserves a dedicated PTT socket row above PCM queue/frame telemetry, preventing PTT IN overlap. Client commits `1fba8300`, `b0069dd4`, `467b80ef`, `aa5d7ae6`, `3d46ad25`; shared renderer commits `f853a155`, `3633acee`, `e634cd5a`. No builds/tests/CI run; screenshot follow-up needed, particularly PTT layout after reload.

- 2026-12-31: Fixed `-Wformat-truncation` in `librustyaxe/v1.2.1-pre` `librustyui/core/patchbay.trunk.c`: trunk endpoint captions now use explicit runtime precision within the fixed label capacity, preserving the socket caption and using remaining space for the terminal ID (`d8fccbdc`). No build/test/CI run.

- 2026-12-31: Local Routing selection latency regression: shared `librustyaxe/v1.2.1-pre` wire renderer recursively recalculated every earlier independent corridor for each cable, compounded by repeated path lookups for splice/highlight passes. Added drawing-pass-scoped route memoization (commit `c779ff61`), plus renderer regression covering repeated route reuse (`20040c54`). Geometry cache is discarded after each paint so moved blocks are rerouted; minimum cable spacing and splice semantics remain intact. No build/CI run; operator to verify six-second selection delay and drag responsiveness.

- 2026-12-31: perf sample of sluggish rrclient showed `rr_gtk_graph_wire_route` 15.36% CPU and `g_bytes_hash` 11.81%. Reduced route geometry keys to 16-byte fingerprints (`librustyaxe/v1.2.1-pre` `ae0540b5`, test `2277df2b`), then skipped expensive geometry-key construction entirely in route-pass-memoized interactive path (`03986b71`, comment `ba6edf13`). Preserve per-paint route memoization; no build/CI run, runtime latency improvement awaits tester verification.
- 2026-12-31: Floating-panel ellipsis double-click now runs existing close/hide action, for normal and compact widgets (`rustyrig-client/v1.2.1-pre` `afa05b67`, `999ed584`, regression `12cfb173`). Single click keeps settings popover; double-click close deferred until GTK event finishes to avoid destroying dispatch target. No build/CI run.

- 2026-12-31: User's 05:10–05:15 rebuilt GTK log confirms continuous 2.2–4.1s Local Routing draws with 67 nodes/32 links, explaining global GTK input/menu/quit starvation. Root-cause hotspot is obstacle-aware maze with up to 12,000 expansions per cable against dense reserved graph obstacles. In `librustyaxe/v1.2.1-pre` `69fd0f1a`, capped dense search at 256 expansions (medium 1200; small retain 12000); previous route-pass memo and hash-key avoidance remain. No builds/CI run. Verify latency and visual routing quality before release.

- 2026-12-31: User approved **whole-branch `v1.2.1-pre` → `main` promotions when the preview successfully builds**, replacing the earlier selectively cherry-pick-tested-only policy. Per user-reported successful build, created true two-parent merge commits: `librustyaxe/main` `140dbafe`, `rustyrig-client/main` `eeff4d0e`, `librustyrig/main` `34ab567d`, and `librustyrig-patchbay/main` `d7be8aa8`. Other checked source repositories were already up-to-date. No assistant build or CI.
- 2026-12-31: PB-06 Local Routing Find Block now has a compact split dropdown for Find Next (F3) and persisted `Only this page` scope while retaining one-click search and Ctrl+F/F3 (`rustyrig-client/v1.2.1-pre` `6cc2cbde`). Compilation/GTK behavior to be verified by user's next build; intentionally not yet promoted to `main`.

- 2026-12-31: Local Routing screenshot follow-up: visually overlapping, saved-origin PCM faceplates can produce a second blue footer beneath a shorter red INACTIVE backplate, especially after transport name wraps. On `rustyrig-client/v1.2.1-pre`, `3720bdfb` + `35abc67c` separate only severely co-located DISTINCT PCM faceplates into a clear location, persist the corrected placement and preserve all other operator positions; do not move while dragging or placing. On `librustyaxe/v1.2.1-pre`, `33ecf194` spreads distinct playback/resampler mixer fan-in turns by geometrically ranked input lanes without changing L/R or the bounded maze; `6a7910f3` adds regression coverage. User screenshot verification pending. No builds/tests/CI executed.

- 2026-12-31: Floating-panel ellipsis double-click close was not reliably reachable because first GtkMenuButton click presented a grabbing popover. `rustyrig-client/v1.2.1-pre` `7ec4d468` defers opening popover by GTK's double-click interval, interprets second click as normal close/hide, and cancels queued menu activation on unmap; normal+compact buttons share handler. Test updated `5a3e5f2c`. Channel Memories leaf row double-click now loads persisted memory and requests RX-only tune on active room/server/VFO (`cb062812`); group headings only expand, single click remains selection. No build/CI executed; GTK interaction verification pending.

- 2026-12-31: UI-01/PB-06 release-cleanup pass: located the existing TUI `rrclient_tui_prompt()` (empty prefix; TUI appends `> `) and verified Add > Special already contains Convert Current Page to IC; these do not require duplicate implementations. Page-manager GTK selected-delete fixture and compact-widget roll menu coverage added on preview; local user build/GTK verification pending.
