#!/usr/bin/env bash
# Confirm the complete checksum-verified CI package set without running
# interactive server/client configuration inside a release container.
# Ordinary user builds must still install successfully before promotion.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
[[ ${RRPK_CI_EPHEMERAL:-0} == 1 ]] || {
    echo "Refusing deferred package finalization outside ephemeral CI" >&2
    exit 1
}
. .last-good.sh
pending=deb/.rrpk-deferred-install
checksums=deb/.rrpk-deferred-install.sha256
[[ -s $pending && -s $checksums && ! -e deb/.rrpk-good.sha256 ]] || {
    echo "Missing deferred CI package set or unexpected success marker" >&2
    exit 1
}
declare -a artifacts=() deferred=() packages=()
declare -A seen=()
while IFS= read -r line || [[ -n $line ]]; do
    case "$line" in
        artifact=*)
            file=${line#artifact=}
            [[ $file =~ ^[A-Za-z0-9][A-Za-z0-9.+_~:%-]*\.deb$ &&
               ! -v seen[$file] ]] || {
                echo "Invalid or duplicate CI artifact: $file" >&2
                exit 1
            }
            seen[$file]=1
            artifacts+=("$file")
            ;;
        package=*) packages+=("${line#package=}") ;;
        deferred-module=*) deferred+=("${line#deferred-module=}") ;;
        scope=*|config=*|module=*) ;;
        *) echo "Unexpected deferred CI record: $line" >&2; exit 1 ;;
    esac
done < "$pending"
(("${#artifacts[@]}" && "${#packages[@]}" && "${#deferred[@]}")) || {
    echo "Incomplete deferred CI build metadata" >&2
    exit 1
}
rrpk_last_good_read_manifest "$PWD/deb" "$PWD/$checksums" || {
    echo "Deferred CI package checksums do not validate" >&2
    exit 1
}
# An exact set match prevents a partial manifest from verifying only a
# subset of the packages built in this invocation.
[[ "${#RRPK_GOOD_FILES[@]}" == "${#artifacts[@]}" ]] || exit 1
for file in "${RRPK_GOOD_FILES[@]}"; do
    [[ -v seen[$file] ]] || {
        echo "Checksum manifest has unexpected package: $file" >&2
        exit 1
    }
done
for file in "${packages[@]}"; do
    file=${file#./deb/}
    [[ -v seen[$file] ]] || {
        echo "Deferred application package not in verified output: $file" >&2
        exit 1
    }
done
rrpk_finalize_debs "$PWD" "${artifacts[@]}"
printf '%s\n' 'CI build complete: checksummed DEBs are verified, application installation remains deferred.'
