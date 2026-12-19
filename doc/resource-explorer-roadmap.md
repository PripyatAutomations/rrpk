# Resource Explorer / Catalog Developer Inspector Roadmap
Updated 2026-12-18. Incremental work on rustyrig-client/main. GTK changes not yet compile-tested.

**Architectural constraints:** Display cached local/remote state without polling. Network fetches, subscriptions and verification only on explicit user action. Clearly label live, cached, stale, unknown, advertised and verified states. Share typed descriptors with the routing editors, rrserver and RustyScript; do not grow block-specific GTK special cases.

## P0 — routing and catalog debugging
- [ ] Reverse connection lookup: from pin/block show upstream/downstream IDs, wires, pages, types; Find in Graph and Copy Splice.
- [ ] Unresolved Resources: missing endpoints/factories, invalid typed sockets and page IDs, incompatible pins/rates, dangling trunks, orphan blocks; distinguish errors from unknown metadata.
- [ ] Catalog Integrity per node: snapshot revision, age, provenance, owner UUID, record/byte counts, estimates vs exact allocations, accepted/rejected/duplicate records, observed RX/TX messages and bytes; compare cached snapshots by stable ID.
- [ ] Upper-left Find (Ctrl+F): search cached stable page/block/plugin/factory/pin/property/wire IDs, names, descriptions and bindings without remote requests.
- [ ] Preserve selection, expansion, scroll and filters after refresh.

## P1 — runtime and scripting
- [ ] Live block diagnostics: lifecycle, last error and time, queue/drop/starvation, formats and sample rates, timestamps. Never pass stale counters off as live.
- [ ] Generic property inspector: typed descriptor, cached value, default, min/max/step/enum/unit, permissions and owner. Explicit edits only through existing providers and graph revision/authorization.
- [ ] Plugin compatibility inspector: Core/GStreamer/LV2/GNU Radio/others; package/factory/version, ABI/API requirements, deps, license, origin, supported rates/formats, pad/pin templates, properties and verified availability. No instantiation during browsing.
- [ ] Runtime subtree: processes/workers (fwdsp/bridge/modems), PID, CPU, memory, restart/failure, audio devices, streams, codecs, subscriptions and transport counters where measured.
- [ ] Security subtree: effective permissions and denial explanation, certificates and trust/SPKI pin state without secrets.
- [ ] Diagnostics subtree: graph errors, performance, catalog health, last-known-good data and timestamps.
- [ ] RustyScript API browser: copy stable IDs and supported get/set examples, never speculative operations.

## P2 — usability / scalability
- [ ] Lazy collapsible provider/package/factory/pages, category preferences, copy ID/path/splice, Find in Graph and sanitized snapshot export.
- [ ] Version and compare snapshots for catalog/graph; point out changes without causing network traffic.
- [ ] Distinguish serialized JSON size, pointer overhead, parsed allocations, GTK row allocations and runtime memory; only label exact measurements as exact.
- [ ] Unify server/client plugin catalogs and local/remote graph inspection using generic typed descriptors.

## Implemented slices (pending compile test)
- [x] Compact Explorer buttons; cached inventory with demand-driven remote refresh.
- [x] Routing pages, block/pin/wire rows, provider property metadata and local graph refresh.
- [x] Enumerated Plugins category; collapsible Core/GStreamer/LV2/GNU Radio/Other server factory groups.
- [x] Lazy local GStreamer/LV2 registry enumeration, factory metadata, package nesting, pad templates and caps.
- [x] Initial copy ID/path/details and server/catalog counts; partial retention of expansion and selection.

- [x] Initial bidirectional navigation: Explorer block context → Find in Local/Remote
  Routing (stable ID / owning site; remote focus requires a cached graph);
  Local/Remote block menu → Inspect in Explorer and Script Console.
- [x] Script Console context is a non-executing comment and exposes a button
  returning to the originating Explorer resource; existing script input is kept.
- [x] Local per-block reverse wiring rows and Copy Splice / Wire Reference;
  structural Unresolved Resources diagnostics for cached graph indices and sockets.
- [x] Remote deferred focus (awaiting host compile/runtime test): pending stable
  block ID stored per host tab, progress in Remote editor footer, exact host
  response selects/centers block and displays Ready; wrong-owner replies,
  invalid response, rejection and timeout must not silently select anything.
- [ ] Verify the Remote deferred-focus path under slow mesh responses, tab
  switching, offline hosts and read-only graphs; run a host build/test.
- [ ] Follow-up: preserve full site UUID through Script Console return jumps
  for relayed mesh hosts; expand navigation from property and pin rows.


Keep this file linked from the central rrpk TODO and update checkbox states only after implementation and validation. 
