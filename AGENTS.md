# RustyRig repository policy

- rrpk is the packaging and source coordination repository; work on `master`.
- `PripyatAutomations/rustyrig-fw` is the retired historical monorepo. **Never make new commits, fixes, features, documentation changes, release tags, or other development changes there.** Never add it to source collections or clone, pull, build, link, install, or package from it as part of rrpk. Historical reads are permitted only to recover old work into its actual owning repository.
- Use the appropriate split repositories for implementation: `rustyrig-rrserver` for server and hardware backends, `rustyrig-client` for client/UI, `librustyrig` and `librustyrig-patchbay` for shared SDK/DSP/graph components, and the other maintained libraries, modem and bridge repositories for their own code.
- For v1.2.1 development, use `v1.2.1-pre` for active source changes. Promote to `main` only after the user's successful build gate. Do not run builds or CI unless explicitly requested.
- Keep `PROGRESS.md` current, including unverified changes and regressions. Manage only explicitly configured source modules. Do not add migration, backup, or quarantine machinery for retired repositories.
