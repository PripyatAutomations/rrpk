#!/usr/bin/env bash
# Package built native RustyRig in the Homebrew cellar, never /usr or /Applications.
# A local formula controls uninstall/reinstall; this is not a published tap.
set -euo pipefail
if [[ $(uname -s) != Darwin ]]; then echo 'macOS only' >&2; exit 2; fi
command -v brew >/dev/null || { echo 'Homebrew required' >&2; exit 2; }
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
mode=${1:-both}
case "$mode" in client|server|both) ;; *) echo "Usage: $0 client|server|both" >&2; exit 2;; esac
work=${RRPK_MACOS_WORK:-"$root/build/macos"}
src=${RRPK_MACOS_SOURCE_DIR:-"$work/src"}
if [[ -z ${RRPK_MACOS_SOURCE_DIR:-} && -d "$root/src/librustyaxe/.git" ]]; then
  src="$root/src"
fi
stage="$work/prefix"
out="$work/homebrew"
mkdir -p "$out"
shasum_file() { shasum -a 256 "$1" | awk '{print $1}'; }
make_formula() {
  local target=$1 name exe class formula archive base version checksum
  if [[ "$target" == client ]]; then
    name=rustyrig-client
    class=RustyrigClient
    exe=rrclient
    base="$src/rustyrig-client"
  else
    name=rustyrig-server
    class=RustyrigServer
    exe=rrserver
    base="$src/rustyrig-rrserver"
  fi
  [[ -x "$base/bin/$exe" ]] || { echo "Missing compiled $exe at $base/bin/$exe" >&2; return 2; }
  [[ -d "$stage/lib" && -x "$stage/libexec/rustyrig/fwdsp" ]] || {
    echo 'Required staged library or DSP worker missing; build first.' >&2; return 2;
  }
  local temp="$out/$name-payload"
  rm -rf "$temp"
  mkdir -p "$temp/bin" "$temp/lib" "$temp/libexec/rustyrig"
  cp "$base/bin/$exe" "$temp/bin/"
  shopt -s nullglob
  local libs=("$stage/lib/"*.dylib)
  (("${#libs[@]}")) || { echo 'No staged RustyRig dylibs found.' >&2; return 2; }
  cp -RP "${libs[@]}" "$temp/lib/"
  cp "$stage/libexec/rustyrig/fwdsp" "$temp/libexec/rustyrig/fwdsp"
  # The private macOS modem workers are part of the client, not the
  # server formula. Only include selected workers staged by the builder.
  if [[ "$target" == client && -d "$stage/libexec/rustyrig/modems" ]]; then
    cp -R "$stage/libexec/rustyrig/modems" "$temp/libexec/rustyrig/"
  fi
  # Embed a revision in Homebrew version so changed source is visible to brew.
  local rev
  rev=$(git -C "$base" rev-parse --short=8 HEAD)
  version="0.1.0.$(date -u +%Y%m%d).$((16#$rev))"
  archive="$out/$name-$version-$(uname -m).tar.gz"
  (cd "$temp" && tar -czf "$archive" bin lib libexec)
  checksum=$(shasum_file "$archive")
  formula="$out/$name.rb"
  cat > "$formula" <<EOF
class $class < Formula
  desc "Experimental RustyRig native macOS $target"
  homepage "https://github.com/PripyatAutomations/rrpk"
  url "file://$archive"
  sha256 "$checksum"
  version "$version"
  depends_on "glib"
  depends_on "openssl@3"
  depends_on "wslay"
  depends_on "argon2"
  depends_on "gstreamer"
  depends_on "gst-plugins-base"
  depends_on "gst-plugins-good"
EOF
  if [[ "$target" == client ]]; then
    cat >> "$formula" <<'EOF'
  depends_on "gtk+3"
  depends_on "ncurses"
EOF
  fi
  if [[ "$target" == server && ${RRPK_MACOS_WITH_HAMLIB:-no} == yes ]]; then
    echo '  depends_on "hamlib"' >> "$formula"
  fi
  cat >> "$formula" <<EOF
  def install
    libexec.install "bin/$exe"
    lib.install Dir["lib/*"]
    libexec.install "libexec/rustyrig"
    (bin/"$exe").write <<~SH
      #!/bin/sh
      export DYLD_LIBRARY_PATH="#{lib}:\${DYLD_LIBRARY_PATH:-}"
      export RR_MODEM_WORKER_DIR="#{libexec}/rustyrig/modems"
      exec "#{libexec}/$exe" "\$@"
    SH
    chmod 0755, bin/"$exe"
  end
end
EOF
  echo "Homebrew formula: $formula"
}
if [[ "$mode" == both || "$mode" == client ]]; then make_formula client; fi
if [[ "$mode" == both || "$mode" == server ]]; then make_formula server; fi
