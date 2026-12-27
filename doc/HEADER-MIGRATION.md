# Native repository header migration

2026-12-09

- librustyrig 1.1.2: shared KISS/AX.25 implementation, public header
  `<librustyrig/kiss.h>`, and regression test.
- rustyrig-client: removed the private modem source include and compile rule;
  requires the shared core SDK and runtime 1.1.2.
- rustyrig-modems: APRS worker and regression test link to the installed core;
  removed its duplicate KISS implementation.
- rrpk: fail-fast compiler scheduling; cancel remaining process groups and
  retain per-component compilation logs on failure.

Audit: run `python3 scripts/audit-headers.py | tee logs/header-audit.log`
after fetching all checkouts (create logs/ first). The audit flags relative
quoted includes whose target is not tracked inside the same source repository.
Generated headers and external dependencies may require separate review.
This is not a substitute for compiler dependency checking.
A complete all-repository build and audit have not yet been verified.

- Shared directory source model moved to librustyrig (29ceb73); both native applications link the installed core, avoiding the server's missing client C file. Compatibility header forwards to the public SDK.
