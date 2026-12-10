# CI layout

- **Toolkit checks**: shell and packaging regression tests, source collections,
  rollback, scheduler, audit fixture and current package staging cleanup.
  Runs on relevant master pushes, pull requests and manual dispatch.
- **Coordinated Debian bundles**: daily Debian stable full build, tests and
  immutable tag/release publishing. Also runs on relevant packaging changes.
- **Debian testing and unstable packages**: weekly and manual compatibility
  builds; artifacts kept for seven days. Not a release publication gate.
- **Shared runtime integration**: manual full SDK/consumer linkage and graph
  audit on current component defaults. No historical feature-branch pins.

The former nightly workflow duplicated coordinated publication; remove it
rather than dispatching a second daily or committing untested candidates to
master. The small packaging workflows were combined without deleting their
test scripts. Old monorepo and experimental-branch staging targets are no
longer part of regular CI. Published tags and existing run history remain
intact.
