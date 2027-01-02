#!/usr/bin/env bash
# Rebuild the RustyRig Debian package set in fresh sid pbuilder chroots.
# Each build starts from the same base tarball; only declared dependencies
# (and prior RustyRig binary packages in the local APT repo) are available.
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
. packaging/report.sh
rrpk_report_begin 'CLEAN DEBIAN BUILD'
rrpk_scope_parse "$@" || { rc=$?; [[ $rc == 10 ]] && exit 0; exit "$rc"; }
rrpk_config_require_buildable || exit $?
# Never use a leftover historical checkout, even on direct or no-update builds.
if [[ -e src/rustyrig-fw || -L src/rustyrig-fw ]]; then
    . scripts/source-git-safety.sh
    rrpk_quarantine_retired_source || exit $?
fi
# A normal clean build archives the current checkouts; explicit selection
# resolves the requested collection before archiving any source.
if [[ -n $RRPK_REF_MODE ]]; then
    bash scripts/fetch-all.sh "$@" || { status=$?; trap - EXIT; exit "$status"; }
fi
for command in pbuilder dpkg-buildpackage dpkg-scanpackages lintian git; do
    command -v "$command" >/dev/null || { echo "Missing $command" >&2; exit 1; }
done
base="${RRPK_PBUILDER_BASE:-$PWD/.pbuilder/sid-base.tgz}"
[[ -f $base ]] || { echo "Create $base with bash setup-clean-chroot.sh" >&2; exit 1; }
rrpk_build_authenticate
build_started=$SECONDS
# Don't let an old local package satisfy a dependency silently.
out="${RRPK_CLEAN_OUTPUT:-$PWD/clean-build}"
mkdir -p "$out"
out=$(realpath "$out")
repo="$out/repository"
results="$out/results"
logs="$out/logs"
hooks="$out/hooks"
mkdir -p "$hooks"
# pbuilder does not refresh APT indices at build start by default.
printf '#!/bin/sh\nset -e\napt-get update\n' > "$hooks/D10apt-update"
chmod 0755 "$hooks/D10apt-update"
mkdir -p "$repo" "$results" "$logs"
# The output set for this invocation must not mix manifests from older runs.
find "$results" -maxdepth 1 -type f \( -name "*.changes" -o -name "*.buildinfo" -o -name "*.deb" \) -delete
# Default to available CPUs; -jN/--jobs=N overrides this.
if [[ -n ${RRPK_BUILD_JOBS:-} ]]; then jobs=$RRPK_BUILD_JOBS; else . packaging/build-config.sh; jobs=$(rrpk_config_cpu_jobs); fi
[[ $jobs =~ ^[1-9][0-9]*$ ]] || { echo "Invalid job count" >&2; exit 2; }
if (( EUID == 0 )); then root=(); else root=(sudo); fi
# For reproducible dependency testing, a fresh APT index per run.
rm -f "$repo"/Packages "$repo"/Packages.gz
find "$repo" -maxdepth 1 -type f \( -name '*.deb' -o -name '*.udeb' \) -delete
debopts="-j$jobs"
mapfile -t modules < <(rrpk_selected_build_modules)
while IFS= read -r m; do
    [[ -z $m ]] || modules+=("$m")
done < <(rrpk_optional_deb_build_modules)
for m in "${modules[@]}"; do
    # Each source has a distinct profile: the shared library can omit GTK
    # for a headless server, while the server itself can omit GPSD/Hamlib.
    module_profiles=$(rrpk_module_build_profiles "$m")
    profile_opts=()
    if [[ -n $module_profiles ]]; then profile_opts=(--profiles "$module_profiles"); fi
    source_dir="$PWD/src/$m"
    [[ -f $source_dir/debian/control && -f $source_dir/debian/changelog ]] ||
        { echo "Missing packaged checkout: $source_dir (run update-all.sh)" >&2; exit 1; }
    [[ -d $source_dir/.git ]] || { echo "Not a Git checkout: $source_dir" >&2; exit 1; }
    work=$(mktemp -d)
    trap 'status=$?; rm -rf "${work:-}"; rrpk_report_exit "$status"' EXIT
    mkdir -p "$work/$m"
    # A committed source snapshot prevents packaging developer build artifacts.
    git -C "$source_dir" archive HEAD | tar -x -C "$work/$m"
    # Do not inadvertently package stale objects or user secrets.
    (
        cd "$work/$m"
        dpkg-buildpackage -S -us -uc -d
    ) >"$logs/$m.source.log" 2>&1 || {
        cat "$logs/$m.source.log" >&2
        exit 1
    }
    dscs=("$work"/*.dsc)
    (("${#dscs[@]}" == 1)) || { echo "Expected one .dsc for $m" >&2; exit 1; }
    # Signed local repositories are preferable for distribution; trusted=yes
    # applies only to this isolated, locally bind-mounted pbuilder environment.
    ( cd "$repo" && dpkg-scanpackages . /dev/null ) > "$repo/Packages" 2>"$logs/apt-index.log"
    gzip -n -kf "$repo/Packages"
    RRPK_REPORT_STAGE="building $m in clean chroot"
    echo "=== clean sid: $m ==="
    if ! "${root[@]}" pbuilder --build --basetgz "$base" \
        --buildresult "$results" \
        --bindmounts "$repo" \
        --hookdir "$hooks" \
        --othermirror "deb [trusted=yes] file://$repo ./" \
        --debbuildopts "$debopts" "${profile_opts[@]}" "${dscs[0]}" >"$logs/$m.build.log" 2>&1; then
        tail -n 100 "$logs/$m.build.log" >&2
        echo "FAILED: $m; see $logs/$m.build.log" >&2
        exit 1
    fi
    # Copy only the packages referenced by this build's latest .changes.
    changes=( "$results"/*.changes )
    (("${#changes[@]}" > 0)) || { echo "No .changes for $m" >&2; exit 1; }
    change=$(ls -t "${changes[@]}" | head -1)
    awk '/^Files:/{f=1;next} f && /^[^ ]/{f=0} f && /\.u?deb$/ {print $5}' "$change" |
      while IFS= read -r deb; do
        [[ -f $results/$deb ]] || exit 1
        cp -f "$results/$deb" "$repo/$deb"
      done
    lintian -EviIL +pedantic --fail-on error,warning "$change" >"$logs/$m.lintian.log" 2>&1 || {
        cat "$logs/$m.lintian.log" >&2; echo "Lintian failed for $m" >&2; exit 1;
    }
    cat "$logs/$m.lintian.log"
    rm -rf "$work"
    trap 'rrpk_report_exit "$?"' EXIT
done
echo "Clean sid builds complete: $results"
echo "Logs: $logs"
RRPK_REPORT_STAGE="package summary"
summary_paths=("$results"/*.deb)
rrpk_package_summary "${summary_paths[@]}"
rrpk_banner success "CLEAN DEBIAN BUILD COMPLETE" \
    "Packages built: ${#summary_paths[@]}" "Output: $results" "Logs: $logs" \
    "Elapsed: $(rrpk_duration "$((SECONDS-build_started))")"
