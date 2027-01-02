#!/usr/bin/env bash
# Release-only Fedora RPM builder. Never touches the host RPM database.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
# Never use a leftover historical checkout, even on direct or no-update builds.
if [[ -e src/rustyrig-fw || -L src/rustyrig-fw ]]; then
    . scripts/source-git-safety.sh
    rrpk_quarantine_retired_source || exit $?
fi
. packaging/build-config.sh
rrpk_config_load
[[ -f /etc/fedora-release ]] || {
  echo 'RPM release builder requires Fedora. Use a Fedora container/runner.' >&2
  exit 2
}
command -v rpmbuild >/dev/null || { echo 'Install rpm-build first.' >&2; exit 2; }
command -v pkg-config >/dev/null || { echo 'Install pkgconf-pkg-config first.' >&2; exit 2; }
collection=${RRPK_RELEASE_COLLECTION:-local}
tag=${RRPK_RELEASE_TAG:-v0.1.0}
for arg in "$@"; do
  case "$arg" in --all|--with-server|--with-client|-j*|-l*) ;; *) echo "Unsupported RPM build argument: $arg" >&2; exit 2 ;; esac
done
[[ $collection =~ ^[a-zA-Z0-9._-]+$ ]] || exit 2
if [[ $tag =~ ^v([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
  version=${BASH_REMATCH[1]}
elif [[ $tag =~ ^[0-9]{8}\.[0-9]{2}-daily$ ]]; then
  version=0.1.0
else
  echo "Invalid release tag: $tag" >&2; exit 2
fi
jobs=${RRPK_BUILD_JOBS:-$(rrpk_config_cpu_jobs)}
[[ $jobs =~ ^[1-9][0-9]*$ ]] || exit 2
work="$root/build/rpm"
stage="$work/stage"
top="$work/rpmbuild"
libdir=/usr/lib64
mkdir -p "$top"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$stage"
for module in librustyaxe librrprotocol librustyrig rustyrig-rrserver rustyrig-client; do
  if [[ "$collection" == local ]]; then
    if [[ ! -d src/$module/.git ]]; then
      git clone --depth 1 "https://github.com/PripyatAutomations/$module.git" "src/$module"
    fi
  else
    bash scripts/ci-pin-source.sh "$module"
  fi
done
# Build against the staged headers and libraries, with no host installation.
export PKG_CONFIG_PATH="$stage$libdir/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
export CPPFLAGS="-I$stage/usr/include ${CPPFLAGS:-}"
# Some split-source Makefiles compile with CFLAGS but omit CPPFLAGS,
# including rrserver's RustyScript runtime link probe. Make the staged
# headers visible to both paths rather than accidentally using host SDKs.
export CFLAGS="-I$stage/usr/include ${CFLAGS:-}"
export LDFLAGS="-L$stage$libdir -Wl,-rpath-link,$stage$libdir ${LDFLAGS:-}"
export LD_LIBRARY_PATH="$stage$libdir:${LD_LIBRARY_PATH:-}"
common=(PREFIX=/usr LIBDIR="$libdir" INCLUDEDIR=/usr/include DESTDIR="$stage")
echo '=== Stage RPM shared runtimes ==='
make -C src/librustyaxe -j"$jobs" all \
  PREFIX=/usr LIBDIR="$libdir" INCLUDEDIR=/usr/include \
  WITH_UI=true WITH_GTK=true WITH_CURSES=true WITH_ALSA=true WITH_PULSE=true WITH_HTTP_CURL=true
make -C src/librustyaxe install "${common[@]}" \
  WITH_UI=true WITH_GTK=true WITH_CURSES=true WITH_ALSA=true WITH_PULSE=true
make -C src/librrprotocol -j"$jobs" all PREFIX=/usr LIBDIR="$libdir"
make -C src/librrprotocol install "${common[@]}"
lv2_choice=$([[ $RRPK_CFG_LV2DSP == 1 ]] && echo yes || echo no)
make -C src/librustyrig -j"$jobs" all PREFIX=/usr LIBDIR="$libdir" WITH_LV2DSP="$lv2_choice"
make -C src/librustyrig install "${common[@]}" WITH_LV2DSP="$lv2_choice"
echo '=== Stage RPM application targets ==='
make -C src/rustyrig-rrserver -j"$jobs" world \
  PREFIX=/usr LIBDIR="$libdir" INCLUDEDIR="$stage/usr/include" \
  WITH_HAMLIB=no USE_GPSD=false USE_GPIO=false USE_RTLSDR=false
make -C src/rustyrig-rrserver install-bin install-modules install-tools install-sql \
  "${common[@]}" INCLUDEDIR="$stage/usr/include" \
  WITH_HAMLIB=no USE_GPSD=false USE_GPIO=false USE_RTLSDR=false
make -C src/rustyrig-client -j"$jobs" world PREFIX=/usr LIBDIR="$libdir" \
  INCLUDEDIR="$stage/usr/include" USE_RTLSDR=false
make -C src/rustyrig-client install-bin install-modules install-assets install-sql \
  "${common[@]}" INCLUDEDIR="$stage/usr/include" USE_RTLSDR=false
# The client source install target includes Debian-only polkit assets and
# mutable configs. Keep RPM buildroot strictly to owned runtime paths.
rm -rf "$stage/etc" "$stage/usr/share/polkit-1"
mkdir -p "$stage/usr/share/doc/rustyrig"
if [[ "$collection" == local ]]; then
  for module in librustyaxe librrprotocol librustyrig rustyrig-rrserver rustyrig-client; do
    printf '%s commit %s\n' "$module" "$(git -C "src/$module" rev-parse HEAD)"
  done > "$stage/usr/share/doc/rustyrig/SOURCE-REFS"
else
  cp "collections/$collection.refs" "$stage/usr/share/doc/rustyrig/SOURCE-REFS"
fi
# Ensure staging really contains native executable/runtime components.
for f in "$stage/usr/bin/rrclient" "$stage/usr/bin/rrserver" \
         "$stage/usr/libexec/rustyrig/fwdsp"; do
  test -x "$f" || { echo "Missing RPM runtime $f" >&2; exit 1; }
done

if ((RRPK_CFG_LV2DSP)); then
  test -x "$stage/usr/libexec/rustyrig/rrlv2dsp" || {
    echo "Native LV2 enabled but staged RPM worker is missing" >&2
    exit 1
  }
fi

# The normal source build embeds executable-relative RPATHs for local runs.
# Fedora packages install their shared libraries into the system loader's
# standard /usr/lib64 path instead. Remove build-tree RUNPATHs from all staged
# ELF binaries and DSOs, rather than disabling RPM's security validation or
# shipping malformed RIGIN entries produced by Make's $ORIGIN expansion.
command -v patchelf >/dev/null || {
  echo 'Fedora packaging requires patchelf to normalize ELF RUNPATHs' >&2
  exit 1
}
while IFS= read -r -d '' f; do
  if readelf -h "$f" >/dev/null 2>&1; then
    patchelf --remove-rpath "$f"
    if readelf -d "$f" | grep -Eq '[(](RPATH|RUNPATH)[)]'; then
      echo "Unexpected RPATH/RUNPATH in staged RPM binary: $f" >&2
      exit 1
    fi
  fi
done < <(find "$stage" -type f -print0)

mkdir -p "$top/SOURCES"
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
  -czf "$top/SOURCES/rustyrig-rpm-stage.tar.gz" -C "$work" stage
cp packaging/rpm/rustyrig.spec "$top/SPECS/"
rpmbuild -bb "$top/SPECS/rustyrig.spec" \
  --define "_topdir $top" \
  --define "_libdir $libdir" \
  --define "rr_version $version" \
  --define "rr_release 1" \
  --define "with_lv2dsp $RRPK_CFG_LV2DSP"
mkdir -p dist/rpm
find "$top/RPMS" -type f -name '*.rpm' -exec cp -v {} dist/rpm/ \;
(cd dist/rpm && sha256sum ./*.rpm > SHA256SUMS)
echo "RPM packages staged in $root/dist/rpm"
