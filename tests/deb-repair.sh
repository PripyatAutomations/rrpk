#!/usr/bin/env bash
# The interrupted-upgrade repair must select only exact cached versions and
# must never run a removing APT transaction. No root privileges needed.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
bash -n "$root/packaging/build-debs.sh"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/deb" "$tmp/bin" "$tmp/pkg/DEBIAN"
arch=$(/usr/bin/dpkg --print-architecture)
package() {
    local name=$1 pkgarch=$2
    cat > "$tmp/pkg/DEBIAN/control" <<EOF
Package: $name
Version: 1.0.6+r30
Architecture: $pkgarch
Maintainer: RustyRig Test <test@example.invalid>
Description: Local upgrade transaction fixture
EOF
    /usr/bin/dpkg-deb --build "$tmp/pkg" \
        "$tmp/deb/${name}_1.0.6+r30_${pkgarch}.deb" >/dev/null
}
package rustyrig-common all
package rustyrig-server "$arch"
cat > "$tmp/bin/dpkg-query" <<'EOF'
#!/bin/sh
if [ "$2" = '-f=${Depends}' ]; then
    case "$3" in
        rustyrig-client) printf '%s' 'hamradio-files, rustyrig-common (= 1.0.6+r30), rustyrig-fwdsp (= 1.0.6+r30)' ;;
        rustyrig-server-hamlib) printf '%s' 'rustyrig-server (= 1.0.6+r30), libc6' ;;
    esac
elif [ "$2" = '-f=${Version}' ]; then
    printf '%s' '1.0.6+r29'
fi
EOF
cat > "$tmp/bin/apt-get" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$RRPK_TEST_LOG"
case " $* " in
    *" --simulate "*)
        if [ "${RRPK_TEST_REMOVAL:-0}" = 1 ]; then
            printf 'Remv rustyrig-client [1.0.6+r30]\n'
        else
            printf 'Inst rustyrig-common [1.0.6+r29] (1.0.6+r30 local)\n'
            printf 'Inst rustyrig-server [1.0.6+r29] (1.0.6+r30 local)\n'
        fi ;;
esac
EOF
chmod +x "$tmp/bin/dpkg-query" "$tmp/bin/apt-get"
export RRPK_TEST_LOG="$tmp/apt.log"
export PATH="$tmp/bin:$PATH"
rrpk_as_root() { "$@"; }
# Load just the side-effect-free declaration, not the complete build script.
source <(sed -n '/^rrpk_repair_local_rustyrig_versions() {/,/^}$/p' \
            "$root/packaging/build-debs.sh")
cd "$tmp"
rrpk_repair_local_rustyrig_versions
grep -Fq -- "--no-remove" "$RRPK_TEST_LOG"
grep -Fq -- 'rustyrig-common_1.0.6+r30_all.deb' "$RRPK_TEST_LOG"
grep -Fq -- "rustyrig-server_1.0.6+r30_${arch}.deb" "$RRPK_TEST_LOG"
[ "$(wc -l < "$RRPK_TEST_LOG")" -eq 2 ]
: > "$RRPK_TEST_LOG"
export RRPK_TEST_REMOVAL=1
if rrpk_repair_local_rustyrig_versions; then
    echo 'Unsafe APT removal unexpectedly accepted' >&2
    exit 1
fi
[ "$(wc -l < "$RRPK_TEST_LOG")" -eq 1 ]
unset RRPK_TEST_REMOVAL
: > "$RRPK_TEST_LOG"
rm -f -- "$tmp/deb/rustyrig-server_1.0.6+r30_${arch}.deb"
if rrpk_repair_local_rustyrig_versions; then
    echo 'Incomplete cached transaction unexpectedly accepted' >&2
    exit 1
fi
[ ! -s "$RRPK_TEST_LOG" ]
printf 'PASS: exact local RustyRig version recovery, no removals, missing-file refusal\n'
