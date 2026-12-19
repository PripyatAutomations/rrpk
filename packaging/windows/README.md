# Windows x64 client port (experimental)

## rrpk commands

From the rrpk root:

```sh
./toolkit win64-deps
./toolkit win64-build
./toolkit win64-installer
```

- **win64-deps** on Debian/Devuan/Ubuntu installs MinGW-w64 cross-tools and
  Linux NSIS (`makensis`); in an MSYS2 UCRT64 shell it installs the native
  client SDK dependencies via `rrclient/win32/install-deps.sh`.
- **win64-build** invokes `packaging/windows/build-client.sh` on native
  MSYS2 UCRT64. It fails explicitly on Linux until the UCRT64 GTK3,
  GStreamer, and RustyRig DLL dependency closure is available to Linux
  MinGW-w64. Installing `mingw-w64` alone does not provide those libraries.
- **win64-installer** uses native MSYS2 staging if running under UCRT64, or
  bundles an *existing*, verified native Win64 stage on a Linux NSIS host.
  A Linux host cannot manufacture an absent Win64 runtime by packaging ELF
  executables. Set `RRPK_WIN64_STAGE=/path/to/win64-stage` to supply the
  staged runtime, optionally `RRPK_WIN64_INSTALLER=/path/to/output.exe`.
  The stage must include the `.rustyrig-win64-stage` marker and
  `manifest.txt`, with real x64 PE client, GTK DLL and audio workers.
  Set `RRPK_WIN64_USE_STAGE=1` under MSYS2 to reuse a previous stage.

CI currently uses **windows-2022 + MSYS2 UCRT64**, *not* a Linux
cross-compiler, and directly runs the same native `build-client.sh` before
NSIS staging. This avoids confusing the older working Windows artifact
with proof that current Linux cross-compilation works.


The **native** Windows build is driven here, not by a Server Core container yet.

- CI: `.github/workflows/windows-client.yml` runs on a Windows desktop runner with MSYS2 **UCRT64**.
- `build-client.sh` checks out shared libraries and the client under `src/`, compiles in dependency order, and requires a real x64 PE `rrclient.exe` without `msys-2.0.dll`.
- The client repository retains `rrclient/win32/rrclient.nsi`, `tools/win64-stage.sh`, and packaged assets.
- Once the client produces both `bin/rrclient.exe` and `bin/rrclient-gtk.dll`, its staging helper resolves DLL imports and NSIS makes an installer.
- CI failures are **expected until native Windows linking is implemented across the libraries**. A Linux `.so`, a smoke-test executable, or a generated file bearing an `.exe` extension must never satisfy the build gate.

## Order of work

1. Port the shared native libraries (RustyAxe, RustyUI/RustyScript, librrprotocol, librustyrig) away from POSIX-only linker flags and SONAMEs.
2. Port the core client and GTK frontend to native PE outputs; address platform APIs (PTY, serial, networking, camera, sound, subprocesses) with Windows backends or explicit disabled features.
3. Validate all DLL imports and produce an unsigned NSIS installer.
4. Add `rustyrig-rrbridge` and modem workers as independently selectable Windows components.
5. Add Server Core Docker for repeatable builds. Use a Windows desktop/VM for GUI, audio and device testing; compilation in Server Core cannot validate those features.

The first CI workflow is deliberately a strict **portability detector**, not a release pipeline.

## First UCRT64 regression

The initial Windows run reached native compilation after installing MSYS2 SDKs,
but failed creating `build/include/librustyaxe` as a Unix symlink. The
`librustyaxe` standalone build now copies headers into that include tree for
UCRT64. Subsequent CI runs must still diagnose any remaining compiler and
Windows API portability issues; no Windows installer is claimed yet.

The next native compile reached `acl.c` and `config.c`, where MinGW lacks
POSIX `arpa/inet.h` and `fnmatch.h`. `librustyaxe` now uses Winsock's
address-parsing headers and a Windows-only GLib wildcard matcher for the
configuration callback patterns. This does not imply the remainder of the
library or client is portable yet.
