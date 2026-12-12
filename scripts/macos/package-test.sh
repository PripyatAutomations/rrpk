#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Package successfully built native binaries for a tester, not distribution.
set -euo pipefail
[[ $(uname -s) == Darwin ]] || { echo 'macOS only' >&2; exit 2; }
target=${1:-}
[[ "$target" == client || "$target" == server ]] || {
  echo "Usage: $0 client|server" >&2; exit 2;
}
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
work=${RRPK_MACOS_WORK:-"$root/build/macos"}
prefix="$work/prefix"
artifacts="$work/artifacts"
arch=$(uname -m)
mkdir -p "$artifacts"
if [[ "$target" == client ]]; then
  executable="$work/src/rustyrig-client/bin/rrclient"
  [[ -x "$executable" ]] || { echo "Client binary not built: $executable" >&2; exit 1; }
  app="$artifacts/RustyRig.app"
  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks" \
           "$app/Contents/Helpers" "$app/Contents/Resources"
  ditto "$work/src/rustyrig-client/bin" "$app/Contents/MacOS"
  ditto "$work/src/rustyrig-client/config" "$app/Contents/Resources/config"
  [[ -d "$work/src/rustyrig-client/sql" ]] &&
    ditto "$work/src/rustyrig-client/sql" "$app/Contents/Resources/sql" || :
  ln -sfn ../MacOS "$app/Contents/Resources/bin"
  [[ -x "$prefix/libexec/rustyrig/fwdsp" ]] &&
    cp "$prefix/libexec/rustyrig/fwdsp" "$app/Contents/Helpers/fwdsp"
  cp -RP "$prefix/lib/"*.dylib "$app/Contents/Frameworks/"
  cat > "$app/Contents/MacOS/RustyRig" <<'EOF'
#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
export DYLD_LIBRARY_PATH="$here/../Frameworks:${DYLD_LIBRARY_PATH:-}"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "$here/../Resources"
exec "$here/rrclient" "$@"
EOF
  chmod +x "$app/Contents/MacOS/RustyRig"
  cat > "$app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.rustyrig.client.experimental</string>
<key>CFBundleName</key><string>RustyRig Experimental</string>
<key>CFBundleExecutable</key><string>RustyRig</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSMicrophoneUsageDescription</key><string>RustyRig uses the microphone only for user-selected audio transmission and voice chat.</string>
</dict></plist>
EOF
  name="rustyrig-macos-client-$arch-unsigned.tar.gz"
  tar -czf "$artifacts/$name" -C "$artifacts" RustyRig.app
else
  executable="$work/src/rustyrig-rrserver/bin/rrserver"
  [[ -x "$executable" ]] || { echo "Server binary not built: $executable" >&2; exit 1; }
  base="$artifacts/RustyRig-server-macos-$arch"
  rm -rf "$base"
  mkdir -p "$base/bin" "$base/lib" "$base/libexec/rustyrig" "$base/Resources"
  cp "$executable" "$base/bin/rrserver"
  cp -RP "$prefix/lib/"*.dylib "$base/lib/"
  [[ -x "$prefix/libexec/rustyrig/fwdsp" ]] &&
    cp "$prefix/libexec/rustyrig/fwdsp" "$base/libexec/rustyrig/fwdsp"
  ditto "$work/src/rustyrig-rrserver/config" "$base/Resources/config"
  [[ -d "$work/src/rustyrig-rrserver/sql" ]] &&
    ditto "$work/src/rustyrig-rrserver/sql" "$base/Resources/sql" || :
  cat > "$base/run-rrserver" <<'EOF'
#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
export DYLD_LIBRARY_PATH="$here/lib:${DYLD_LIBRARY_PATH:-}"
cd "$here/Resources"
exec "$here/bin/rrserver" "$@"
EOF
  chmod +x "$base/run-rrserver"
  name="rustyrig-macos-server-$arch-unsigned.tar.gz"
  tar -czf "$artifacts/$name" -C "$artifacts" "$(basename "$base")"
fi
cat > "$artifacts/README-test.txt" <<'EOF'
EXPERIMENTAL macOS source-built RustyRig. Unsigned and not notarized.
Requires Homebrew runtime libraries (not a self-contained release).
Begin with --help and receive-only tests. Do not connect physical PTT/TX.
Report architecture, macOS version, terminal logs and otool -L output.
Do not post credentials, private keys or sensitive configuration files.
EOF
echo "$artifacts/$name"
