# Native macOS build driver (experimental)

Run `bash scripts/macos/build-native.sh client`, `server`, or `both` on a
Mac with Xcode Command Line Tools and Homebrew. This does **not** use Wine,
MSYS, Debian packages, sudo, or install RustyRig into the system.

Install prerequisites first (GTK3 is only needed for client builds):

```sh
brew install make coreutils pkgconf glib openssl@3 wslay argon2 \
  sqlite ncurses gstreamer gst-plugins-base gst-plugins-good opus flac libusb
brew install gtk+3 # client only
bash scripts/macos/build-native.sh both
```

The script puts source clones under `build/macos/src` and dependencies under
`build/macos/prefix`. Existing Git checkouts are **not updated or reset**.
Delete or update those source checkouts explicitly when testing newer commits.
`RRPK_MACOS_WORK` may select another work directory.

This is a native **build probe**, not yet an installable, signed or notarized
macOS application. No physical rig or PTT should be connected during first
startup tests. The macOS CI matrix compiles client and server independently.

After an executable links, inspect its Mach-O dependencies with `otool -L`
and test with its staged dylibs using the build script's `DYLD_LIBRARY_PATH`.
The server should initially be receive-only, with GPIO, Hamlib and SDR USB
modules disabled, and should be tested against an existing Linux client.

For Louis's testing report the architecture (`uname -m`), macOS version,
first failing compiler/linker command, and `otool -L` output. Never include
TLS private keys or credentials in public logs.
