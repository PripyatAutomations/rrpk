#!/bin/bash
set -euo pipefail
shopt -s nullglob

cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
. .last-good.sh
. ./packaging/rebuild-state.sh
. ./packaging/debconf-gate.sh
. packaging/report.sh
. packaging/optional-removals.sh
rrpk_report_begin 'DEBIAN BUILD'
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }
rrpk_config_require_buildable || exit $?
# Never use a leftover historical checkout, even on direct or no-update builds.
if [[ -e src/rustyrig-fw || -L src/rustyrig-fw ]]; then
    . scripts/source-git-safety.sh
    rrpk_quarantine_retired_source || exit $?
fi
# Stop before touching dpkg or build manifests if rrpk upgrades itself.
if [[ ${RRPK_SOURCES_UPDATED:-0} != 1 ]]; then
    ./scripts/update-all.sh "$@" || { status=$?; trap - EXIT; exit "$status"; }
fi
rrpk_build_authenticate
build_started=$SECONDS
RRPK_REPORT_STAGE="initialization"
rrpk_note step CONFIG "Debian package selection: $RRPK_SCOPE (audio-backends: $RRPK_AUDIO_BACKENDS; headless-audio: $RRPK_HEADLESS_AUDIO)"
# Default to the modem page's saved SSTV selection. An explicit
# WITH_SSTV override (used by distribution/CI builds) still wins and must
# also change the build profile's worker allowlist, not just the Make flag.
if [[ ${WITH_SSTV+x} ]]; then
    case "$WITH_SSTV" in
        yes|true|1) RRPK_CFG_MODEM_SSTV=1 ;;
        no|false|0) RRPK_CFG_MODEM_SSTV=0 ;;
        *) echo "Invalid WITH_SSTV=$WITH_SSTV (expected yes or no)" >&2; exit 2 ;;
    esac
else
    if ((RRPK_CFG_MODEMS && RRPK_CFG_MODEM_SSTV)); then
        WITH_SSTV=yes
    else
        WITH_SSTV=no
    fi
fi
export WITH_SSTV
rrpk_note step CONFIG "SSTV decoder build: WITH_SSTV=$WITH_SSTV"

mkdir -p deb
# Only completed, checksum-verified builds may replace last-good/.
# On failure, a partial deb/ remains for debugging; last-good/ stays intact.
rrpk_last_good_backup "$PWD"
rm -f -- deb/.rrpk-good.sha256 deb/.rrpk-sources.refs
current_build_debs=()
# Redirected/piped builds must not launch debconf-driven application installs.
defer_app_install=0
if [[ ! -t 0 || ! -t 1 || ! -t 2 ]]; then defer_app_install=1; fi
deferred_app_debs=()
deferred_app_modules=()
rm -f -- deb/.rrpk-deferred-install deb/.rrpk-deferred-install.sha256
new_count=0
reused_count=0
RRPK_REPORT_STAGE="package database and build preparation"

# Treat -jN as the total compiler budget across concurrently built sources.
# Install dependency layers serially; never run concurrent APT transactions.
# Default to available CPUs unless an explicit -jN/--jobs=N or DEB_BUILD_OPTIONS
# parallel=N overrides it. Never pass compiler parallelism to APT.
jobs="${RRPK_BUILD_JOBS:-}"
if [[ -n "$jobs" ]]; then
    # Command-line selection supersedes inherited Debian job settings.
    DEB_BUILD_OPTIONS=" ${DEB_BUILD_OPTIONS:-} "
    DEB_BUILD_OPTIONS=$(sed -E 's/(^|[[:space:]])parallel=[^[:space:]]+//g' <<< "$DEB_BUILD_OPTIONS" | xargs)
    export DEB_BUILD_OPTIONS="${DEB_BUILD_OPTIONS:+$DEB_BUILD_OPTIONS }parallel=$jobs"
else
    options=" ${DEB_BUILD_OPTIONS:-} "
    if [[ $options =~ [[:space:]]parallel=([^[:space:]]+) ]]; then
        jobs="${BASH_REMATCH[1]}"
    else
        . packaging/build-config.sh
        jobs=$(rrpk_config_cpu_jobs)
        export DEB_BUILD_OPTIONS="${DEB_BUILD_OPTIONS:+$DEB_BUILD_OPTIONS }parallel=$jobs"
    fi
fi
if [[ ! "$jobs" =~ ^[1-9][0-9]*$ ]]; then
    echo "Invalid build parallelism: $jobs (expected positive integer)" >&2
    exit 1
fi
# Explicit menuconfig opt-in for automatic Debian debug-symbol packages.
# Disabling dbgsym does not disable ordinary binary stripping.
if ((RRPK_CFG_DEBUG_SYMBOLS)); then
    DEB_BUILD_OPTIONS=$(sed -E 's/(^|[[:space:]])noautodbgsym([[:space:]]|$)/ /g' \
        <<< " ${DEB_BUILD_OPTIONS:-} " | xargs)
    export DEB_BUILD_OPTIONS
    rrpk_note step CONFIG "Automatic debug-symbol packages: enabled"
else
    case " ${DEB_BUILD_OPTIONS:-} " in
        *" noautodbgsym "*) ;;
        *) export DEB_BUILD_OPTIONS="${DEB_BUILD_OPTIONS:+$DEB_BUILD_OPTIONS }noautodbgsym" ;;
    esac
    rrpk_note step CONFIG "Automatic debug-symbol packages: disabled"
fi
rrpk_apply_load_limit
rrpk_note step CONFIG "Make load limit: ${RRPK_BUILD_LOAD:-inherited/default}"
rrpk_note step CONFIG "Debian build parallelism: -j$jobs (DEB_BUILD_OPTIONS=$DEB_BUILD_OPTIONS)"

# Only package-manager operations need root. Keep Git, package builds and
# generated files owned by the invoking user. A root invocation works even
# on minimal hosts without sudo installed.
rrpk_as_root() {
    # SDK packages (notably rustyrig-common's optional map download
    # question) must never invoke debconf's interactive frontend while
    # stdout/stderr is redirected. Application packages are deferred below.
    if ((defer_app_install)); then
        if (( EUID == 0 )); then
            env DEBIAN_FRONTEND=noninteractive "$@"
        else
            sudo -- env DEBIAN_FRONTEND=noninteractive "$@"
        fi
    elif (( EUID == 0 )); then
        "$@"
    else
        sudo -- "$@"
    fi
}


# Offer a one-time, explicitly approved dependency repair. Running the
# installer as a child returns here, so the current build wave and its cache
# state are retained. Never prompt or request sudo in CI/piped builds.
rrpk_offer_build_deps() {
    local source=$1 answer config
    if ((defer_app_install)) || [[ ${CI:-} == true || ${RRPK_CI_EPHEMERAL:-0} == 1 ]] ||
       ! (: </dev/tty >/dev/tty) 2>/dev/null; then
        echo "Unmet build dependencies for $source. Run ./toolkit install-deps, then retry ./toolkit build." >&2
        return 1
    fi
    printf 'Install missing build dependencies and continue building %s? [Y/n] ' "$source" >/dev/tty
    IFS= read -r answer </dev/tty || return 1
    case "${answer,,}" in
        ''|y|yes) ;;
        *)
            echo 'Dependency installation declined; build stopped without installing dependencies.' >&2
            return 1 ;;
    esac
    # The builder, unlike toolkit's top-level install-deps action, must not
    # exec the installer: its own pending build wave resumes afterwards.
    . packaging/sudo-consent.sh
    rrpk_sudo_consent 'installing missing build dependencies' || return 1
    config=${RRPK_CONFIG_FILE:-"$PWD/.rrpk-build.conf"}
    [[ $config == /* ]] || config="$PWD/$config"
    if ! rrpk_as_root env RRPK_CONFIG_FILE="$config" bash packaging/install-deps-deb.sh; then
        echo 'Dependency installation failed; build stopped.' >&2
        return 1
    fi
    return 0
}

# Restore the specific shared packages needed by an interrupted RustyRig
# upgrade, if their EXACT .debs are already in rrpk's local build outputs.
# Never downgrade, remove packages, or guess a version from the filename.
rrpk_repair_local_rustyrig_versions() {
    local common_deps server_deps required_common required_server
    local name wanted installed expected_arch file found
    local -a missing=() repairs=()
    common_deps=$(dpkg-query -W -f='${Depends}' rustyrig-client 2>/dev/null || true)
    server_deps=$(dpkg-query -W -f='${Depends}' rustyrig-server-hamlib 2>/dev/null || true)
    [[ -n $server_deps ]] || server_deps=$(dpkg-query -W -f='${Depends}' rustyrig-server-gpsd 2>/dev/null || true)
    required_common=$(sed -nE 's/.*rustyrig-common[[:space:]]*\(=[[:space:]]*([^)]*)\).*/\1/p' <<< "$common_deps")
    required_server=$(sed -nE 's/.*rustyrig-server[[:space:]]*\(=[[:space:]]*([^)]*)\).*/\1/p' <<< "$server_deps")
    if [[ -z $required_common || -z $required_server || $required_common != "$required_server" ]]; then
        echo "Cannot infer one consistent RustyRig version from unpacked client and server modules." >&2
        return 1
    fi
    for name in rustyrig-common rustyrig-server; do
        wanted=$required_common
        installed=$(dpkg-query -W -f='${Version}' "$name" 2>/dev/null || true)
        [[ $installed != "$wanted" ]] || continue
        expected_arch=all
        [[ $name != rustyrig-server ]] || expected_arch=$(dpkg --print-architecture)
        found=''
        for file in "./deb/${name}_${wanted}_"*.deb \
                    "./src/${name}_${wanted}_"*.deb; do
            [[ -f $file ]] || continue
            if [[ $(dpkg-deb -f "$file" Package 2>/dev/null) == "$name" &&
                  $(dpkg-deb -f "$file" Version 2>/dev/null) == "$wanted" &&
                  $(dpkg-deb -f "$file" Architecture 2>/dev/null) == "$expected_arch" ]]; then
                found=$file
                break
            fi
        done
        if [[ -z $found ]]; then
            missing+=("${name}_${wanted}_${expected_arch}.deb")
        else
            repairs+=("$found")
        fi
    done
    if ((${#missing[@]})); then
        printf 'Missing matching local packages needed to repair the installation:\n' >&2
        printf '  %s\n' "${missing[@]}" >&2
        echo "Build/obtain these exact package versions before attempting configuration." >&2
        return 1
    fi
    ((${#repairs[@]})) || return 1
    echo "Attempting bounded, non-removing RustyRig repair using:"
    printf '  %s\n' "${repairs[@]}"
    local plan
    if ! plan=$(LC_ALL=C rrpk_as_root apt-get --no-install-recommends \
            --no-remove --assume-no --simulate install -- "${repairs[@]}"); then
        echo "APT could not simulate a safe local version repair." >&2
        return 1
    fi
    if grep -Eq '^(Remv |Purg )' <<< "$plan"; then
        echo "APT proposed removing packages; rejecting local version repair." >&2
        return 1
    fi
    rrpk_as_root apt-get install -y --no-install-recommends \
        --no-remove -- "${repairs[@]}"
}

# A previous interrupted APT run can leave packages unpacked but not
# configured, including RustyRig's shared libraries. Finish ONLY the pending
# configure/trigger operations; never run an automatic apt --fix-broken
# transaction here because that may propose removing client/server packages.
# Check before update-all to avoid stashing/building against a broken dpkg DB.
if ! audit=$(rrpk_as_root dpkg --audit); then
    echo "Unable to inspect the Debian package database (dpkg --audit)." >&2
    exit 1
fi
if [[ -n "$audit" ]]; then
    if ((defer_app_install)); then
        printf 'Unfinished dpkg operations require a real terminal:\n%s\n' "$audit" >&2
        echo "Stop before dpkg --configure -a; repair interactively before rebuilding." >&2
        exit 2
    fi
    printf 'Unfinished dpkg operations found; attempting dpkg --configure -a:\n%s\n' "$audit" >&2
    if ! rrpk_as_root dpkg --configure -a; then
        echo "dpkg could not finish configuration. Checking for an interrupted RustyRig version upgrade..." >&2
        if ! rrpk_repair_local_rustyrig_versions ||
           ! rrpk_as_root dpkg --configure -a; then
            echo "Package configuration still failed; stop before rebuilding." >&2
            echo "Inspect dpkg --audit and local deb/ artifacts; do not use an automatic removal transaction." >&2
            exit 1
        fi
    fi
    if ! audit=$(rrpk_as_root dpkg --audit); then
        echo "Unable to recheck the Debian package database." >&2
        exit 1
    fi
    if [[ -n "$audit" ]]; then
        printf 'Unfinished dpkg operations remain:\n%s\n' "$audit" >&2
        echo "Package configuration still needs repair; stopping before build." >&2
        exit 1
    fi
fi



# One full inventory/approval before any SDK/app package upgrades.
# APT simulation must match the exact expected optional removal set.
RRPK_REPORT_STAGE="up-front optional package cleanup"
rrpk_optional_removal_preflight || {
    echo "Optional package cleanup not approved or unsafe; no build started." >&2
    exit 1
}
RRPK_REPORT_STAGE="building source packages"

# Build only the explicitly selected source repositories and their SDK
# prerequisites. A client-only build must not compile the server, modem
# workers, or SDR bridges unless enabled in rrpk menuconfig.
BUILD=$(rrpk_selected_build_modules | paste -sd' ' -)
# Optional repos become Debian build inputs when their own packaging exists.
# Newly created/empty repos remain tracked sources, not build failures.
optional_deb_modules=()
if [[ -z ${RRPK_PACKAGE_TARGET:-} ]]; then
    mapfile -t optional_deb_modules < <(rrpk_optional_deb_build_modules)
fi
for module in "${optional_deb_modules[@]}"; do
    echo "Optional Debian source package ready: $module"
    BUILD+=" $module"
done


# Source-local build keys and independently retained verified artifacts.
mkdir -p deb/.rrpk-build-cache
. packaging/build-cache.sh
rrpk_sdk_header_key() {
    local roots=() root
    for root in librustyrig rustyrig rrgpio rrbridge libfwdspmgr fwdsp rrpb; do
        [[ ! -d /usr/include/$root ]] || roots+=("/usr/include/$root")
    done
    ((${#roots[@]})) || { echo "rustyrig-dev headers are not installed" >&2; return 1; }
    find "${roots[@]}" -type f -name '*.h' -print0 |
        LC_ALL=C sort -z |
        xargs -0 -r sha256sum |
        sha256sum | awk '{print $1}'
}

. packaging/build-schedule.sh

# Source names and output prefixes must be unique because dpkg-buildpackage
# writes binary artifacts into the shared src/ parent directory.
declare -A module_key=() module_inputs=() module_source=() module_profile=() module_started_at=() module_number=() seen_source=() module_needs_build=() module_cached_safe=()
selected_modules=()
for x in $BUILD; do
    if [[ $x == rustyrig-client && $RRPK_SCOPE == server ]]; then
        rrpk_note warn SKIP "$x (server-only build)"
        continue
    fi
    if [[ $x == rustyrig-rrserver && $RRPK_SCOPE == client ]]; then
        rrpk_note warn SKIP "$x (client-only build; FWDSP is now in librustyrig)"
        continue
    fi
    selected_modules+=("$x")
done
rrpk_schedule_validate "${selected_modules[@]}"
module_total=${#selected_modules[@]}
rrpk_note step PLAN "$module_total source packages; total compiler budget -j$jobs"
module_index=0
mkdir -p logs/build
run_logs=$(mktemp -d "$PWD/logs/build/run.XXXXXXXX")
rrpk_note step LOGS "$run_logs"

rrpk_compile_module() {
    local x=$1 worker_jobs=$2 dir="src/$1" source build_profiles
    source=${module_source[$x]}
    build_profiles=${module_profile[$x]}
    # Only the binary package version changes. Restore the tracked release
    # changelog even on a failed build; never invoke bump-version.
    (
        cd "$dir"
        exec 9>"$(git rev-parse --git-path rrpk-deb-build.lock)"
        flock 9
        changelog=debian/changelog
        backup=$(mktemp)
        cp -p "$changelog" "$backup"
        trap 'cp -p "$backup" "$changelog"; rm -f "$backup"' EXIT
        trap 'exit 130' INT
        trap 'exit 143' TERM
        base=$(dpkg-parsechangelog -S Version)
        # Separate counter for each release, local to this checkout.
        counter="$(git rev-parse --git-path "rrpk-deb-revision-$base")"
        last=0
        if [[ -f "$counter" ]]; then read -r last < "$counter"; fi
        [[ "$last" =~ ^(0|[1-9][0-9]{0,14})$ ]] || { echo "Invalid Debian build counter" >&2; exit 1; }
        revision=$((last + 1))
        if [[ -n ${RRPK_BUILD_REVISION:-} ]]; then
            [[ $RRPK_BUILD_REVISION =~ ^[1-9][0-9]{0,14}$ ]] || { echo "Invalid requested build revision" >&2; exit 1; }
            (( RRPK_BUILD_REVISION > last )) || { echo "Requested build revision is not newer than local counter" >&2; exit 1; }
            revision=$RRPK_BUILD_REVISION
        fi
        printf '%s\n' "$revision" > "$counter"
        # +r sorts after the previous +build timestamp suffix in dpkg.
        version="${base}+r${revision}"
        dpkg --validate-version "$version"
        # Change only the version on the top entry, retaining release notes.
        sed -i "1s/([^)]*)/($version)/" "$changelog"
        [[ $(dpkg-parsechangelog -S Version) == "$version" ]]
        echo "Debian build version: $version (release: $base)"
        if [[ -n "$build_profiles" ]]; then
            export DEB_BUILD_PROFILES="$build_profiles"
        else
            unset DEB_BUILD_PROFILES
        fi
        DEB_BUILD_OPTIONS=$(sed -E 's/(^|[[:space:]])parallel=[^[:space:]]+//g' <<< " ${DEB_BUILD_OPTIONS:-} " | xargs)
        export DEB_BUILD_OPTIONS="${DEB_BUILD_OPTIONS:+$DEB_BUILD_OPTIONS }parallel=$worker_jobs"
        # Skipping dpkg's pre-build clean must NOT reuse Debian packaging
        # state from an earlier +rN build. In particular, debian/files can
        # still reference an old .buildinfo, causing dpkg-genchanges to
        # fail after all compilation and packaging completed. dh_clean
        # clears debhelper staging/metadata without deleting compiler objects.
        dh_clean
        # Pass the chosen count into the package's make/deb wrapper too.
        # dpkg-buildpackage has its own make process and cannot borrow
        # rrpk's jobserver; DEB_BUILD_OPTIONS=parallel=N alone does not
        # control every repository's make deb recipe.
        # rrpk_rebuild_prepare already performed any required clean. Do not
        # let dpkg-buildpackage invoke debian/rules clean again: that destroys
        # incremental compiler objects for even a one-line source edit.
        # Standalone make deb retains dpkg's normal clean by default.
        # OPT_NOTIFY selects both the libnotify-dev SDK and the actual GTK
        # feature. Carry it through dpkg-buildpackage to debian/rules.
        export RRPK_OPT_NOTIFY="$RRPK_CFG_OPT_NOTIFY"
        make deb RRPK_INCREMENTAL_PACKAGE=1 DEB_BUILD_JOBS="$worker_jobs" WITH_SSTV="$WITH_SSTV"
    )


}

# Upgrading the shared worker and its exact-version debug package must
# happen in the SAME APT transaction as a legacy server that pins FWDSP.
# A scalar here only deferred rustyrig-fwdsp and left its -dbgsym package
# in the earlier librustyrig transaction, making APT fail.
deferred_fwdsp=()
rrpk_install_module() {
    local x=$1 source cache_key module_started module_index
    local defer_fwdsp=0 hold_fwdsp=0 server_status server_dep old_worker
    local installed_worker new_worker client_min deb package_name
    source=${module_source[$x]}
    cache_key=${module_key[$x]}
    module_started=${module_started_at[$x]}
    module_index=${module_number[$x]}
    changes=( "src/${source}_"*.changes )
    ((${#changes[@]})) || {
        echo "No .changes manifest for $source" >&2
        exit 1
    }

    mapfile -t debs < <(
        awk '/^Files:/{f=1;next}
             f && /^[^ ]/{f=0}
             f && /\.deb$/ {print $5}' "${changes[@]}" |
        sort -u
    )

    ((${#debs[@]})) || {
        echo "No binary packages listed for $source" >&2
        exit 1
    }

    # Decide on the FWDSP *family* before enumerating packages. dpkg
    # emits rustyrig-fwdsp-dbgsym before rustyrig-fwdsp, so detecting
    # the old server version inside the main package's loop iteration
    # is too late to prevent the debug package from being installed.
    if [[ $x == librustyrig ]]; then
        server_status=$(dpkg-query -W -f='${Status}' rustyrig-server 2>/dev/null || true)
        server_dep=$(dpkg-query -W -f='${Depends}' rustyrig-server 2>/dev/null || true)
        old_worker=$(sed -nE 's/.*rustyrig-fwdsp \(= ([^)]+)\).*/\1/p' <<< "$server_dep")
        for deb in "${debs[@]}"; do
            [[ $(dpkg-deb -f "src/$deb" Package) == rustyrig-fwdsp ]] || continue
            new_worker=$(dpkg-deb -f "src/$deb" Version)
            if [[ $server_status == 'install ok installed' && -n $old_worker &&
                  $new_worker != "$old_worker" ]]; then
                if [[ $RRPK_SCOPE == client ]]; then
                    installed_worker=$(dpkg-query -W -f='${Status} ${Version}' rustyrig-fwdsp 2>/dev/null || true)
                    client_min=$(sed -nE 's/.*rustyrig-fwdsp \(>= ([^)]+)\).*/\1/p' src/rustyrig-client/debian/control | head -n1)
                    if [[ -z $client_min || $installed_worker != "install ok installed $old_worker" ]] ||
                       ! dpkg --compare-versions "$old_worker" ge "$client_min"; then
                        echo "Installed server pins FWDSP=$old_worker but client requires ${client_min:-an unknown minimum}." >&2
                        echo "Use ./toolkit build --all for a coordinated server and FWDSP upgrade." >&2
                        exit 1
                    fi
                    hold_fwdsp=1
                else
                    defer_fwdsp=1
                fi
            fi
            break
        done
    fi

    packages=()
    for deb in "${debs[@]}"; do
        [[ -f "src/$deb" ]] || {
            echo "Missing package: src/$deb" >&2
            exit 1
        }

        package_name=$(dpkg-deb -f "src/$deb" Package)
        if ! rrpk_scope_package "$package_name"; then
            echo "ERROR: $source generated $package_name despite --$RRPK_SCOPE build selection." >&2
            echo "Fix the Debian build profile rather than filtering unwanted packages after building." >&2
            exit 1
        fi
        mv -f -- "src/$deb" "deb/$deb"
        current_build_debs+=("$deb")
        new_count=$((new_count + 1))
        # Any older package that still emits -dbgsym stays in deb/ as an artifact,
        # but must never join the default APT transaction.
        if [[ $package_name == *-dbgsym ]] && ((!RRPK_CFG_DEBUG_SYMBOLS)); then
            rrpk_note step SKIP "Not installing optional debug symbols: $package_name"
            continue
        fi
        if [[ $package_name == rustyrig-fwdsp ]]; then
            if ((hold_fwdsp)); then
                rrpk_note warn HOLD "Keeping installed FWDSP for legacy server; not installing $package_name"
                continue
            fi
            if ((defer_fwdsp)); then
                deferred_fwdsp+=("./deb/$deb")
                rrpk_note step DEFER "Installing $package_name together with updated rrserver"
                continue
            fi
        fi
        if rrpk_audio_package_selected "$package_name"; then
            packages+=( "./deb/$deb" )
        else
            echo "Built $package_name; skipping installation (audio backend choice)"
        fi
    done

    # Keep build manifests alongside the binaries.
    for changes_file in "${changes[@]}"; do
        buildinfo="${changes_file%.changes}.buildinfo"
        [[ ! -f $buildinfo ]] || mv -f -- "$buildinfo" deb/
        mv -f -- "$changes_file" deb/
    done

    if [[ $x == rustyrig-rrserver && ${#deferred_fwdsp[@]} -gt 0 ]]; then
        packages+=("${deferred_fwdsp[@]}")
        deferred_fwdsp=()
    fi
    printf '  %s\n' "${packages[@]}"

    # Client-only installations can run noninteractively. When an included
    # server needs first-time setup, defer BOTH apps as a coordinated set:
    # an upgraded client may depend on the not-yet-installed server SDK.
    # Configured server upgrades and independent client builds proceed.
    if ((defer_app_install)) && [[ $RRPK_SCOPE != client ]] &&
       [[ $x == rustyrig-rrserver || $x == rustyrig-client ]] &&
       rrpk_server_needs_debconf; then
        deferred_app_debs+=("${packages[@]}")
        deferred_app_modules+=("$x")
        rrpk_note warn DEFER "$source: first-time site setup required; run ./toolkit install without redirection"
        return 0
    fi

    # On a fresh server install, collect site identity and admin credentials
    # before APT unpacks/configures the package. Otherwise postinst may fail
    # closed, leaving server and its dependents half-configured.
    if [[ $x == rustyrig-rrserver ]] && rrpk_server_needs_debconf; then
        server_deb=''
        for deb in "${packages[@]}"; do
            if [[ $(dpkg-deb -f "$deb" Package) == rustyrig-server ]]; then
                server_deb=$deb
                break
            fi
        done
        if [[ -n $server_deb ]]; then
            if [[ ! -t 0 || ! -t 1 || ! -t 2 ]]; then
                echo "Fresh server setup requires a terminal; package installation deferred." >&2
                exit 2
            fi
            dpkg_preconfigure=$(command -v dpkg-preconfigure || true)
            if [[ -z $dpkg_preconfigure && -x /usr/sbin/dpkg-preconfigure ]]; then
                dpkg_preconfigure=/usr/sbin/dpkg-preconfigure
            fi
            if [[ -n $dpkg_preconfigure ]]; then
                rrpk_note step CONFIG "Collecting server identity/admin setup before package installation"
                rrpk_as_root env DEBIAN_FRONTEND=readline "$dpkg_preconfigure" \
                    --frontend=readline "$server_deb" || {
                    echo "Server setup was cancelled; no server packages installed." >&2
                    exit 1
                }
            else
                rrpk_note warn CONFIG "dpkg-preconfigure unavailable; APT must prompt for server identity and admin credentials"
            fi
        fi
    fi

    # On a first install, configure the base server in its own APT transaction.
    # Otherwise dpkg continues configuring all optional packages after a
    # failed server postinst, leaving a misleading cascade of broken add-ons.
    # Do NOT split upgrades: installed optional packages may pin the old
    # server version, requiring the base and add-ons in one transaction.
    if [[ $x == rustyrig-rrserver ]]; then
        local base_server_deb='' base_server_status='' base_server_version=''
        local -a base_server_transaction=()
        for deb_item in "${packages[@]}"; do
            if [[ $(dpkg-deb -f "$deb_item" Package) == rustyrig-server ]]; then
                base_server_deb=$deb_item
            elif [[ $(dpkg-deb -f "$deb_item" Package) == rustyrig-fwdsp ]]; then
                # A legacy server may have pinned FWDSP to the old version;
                # when staged above, keep that dependency with the server.
                base_server_transaction+=("$deb_item")
            fi
        done
        base_server_status=$(dpkg-query -W -f='${Status}' rustyrig-server 2>/dev/null || true)
        if [[ -n $base_server_deb && $base_server_status != 'install ok installed' ]]; then
            base_server_transaction=("$base_server_deb" "${base_server_transaction[@]}")
            rrpk_note step INSTALL "Configuring base rustyrig-server before optional modules"
            local base_plan
            base_plan=$(LC_ALL=C rrpk_as_root apt-get --assume-no --no-remove \
                --no-install-recommends --simulate install -- "${base_server_transaction[@]}") || {
                echo "Base server dependency preflight failed. Nothing from the server package set was installed." >&2
                exit 1
            }
            if grep -Eq '^(Remv |Purg )' <<< "$base_plan"; then
                echo "APT proposes removing packages for base server setup. Refusing." >&2
                grep -E '^(Remv |Purg )' <<< "$base_plan" >&2
                exit 1
            fi
            if ! rrpk_as_root apt-get install -y --no-remove \
                 --no-install-recommends -- "${base_server_transaction[@]}"; then
                echo "Base rustyrig-server failed configuration; optional server modules were NOT installed." >&2
                echo "Inspect dpkg --audit and the rustyrig-server postinst error above." >&2
                exit 1
            fi
            base_server_version=$(dpkg-deb -f "$base_server_deb" Version)
            if [[ $(dpkg-query -W -f='${Status} ${Version}' rustyrig-server 2>/dev/null || true) != \
                  "install ok installed $base_server_version" ]]; then
                echo "Base rustyrig-server is not fully configured at $base_server_version; stopping." >&2
                exit 1
            fi
            local base_audit
            base_audit=$(rrpk_as_root dpkg --audit) || {
                echo "Unable to verify dpkg after base server configuration." >&2
                exit 1
            }
            if [[ -n $base_audit ]]; then
                printf 'dpkg reports unfinished packages after base server setup:\n%s\n' "$base_audit" >&2
                echo 'Optional server modules will not be installed.' >&2
                exit 1
            fi
        fi
    fi

    RRPK_REPORT_STAGE="installing $source"
    rrpk_note step INSTALL "[$module_index/$module_total] $source: ${#packages[@]} packages"
    # Shared SDK upgrades can make APT propose removing an installed
    # application whose dependency range has not yet been rebuilt. A
    # client-only build must never remove the server, or vice versa.
    # Check the exact transaction before any package is installed.
    simulation=$(LC_ALL=C rrpk_as_root apt-get --assume-no --no-install-recommends --simulate install -- "${packages[@]}") || {
        echo "APT could not resolve the proposed $source installation; nothing installed for this component." >&2
        exit 1
    }
    # Only installed debug-symbol packages paired with binaries from this
    # exact verified local .deb transaction can be removed automatically.
    local -a RRPK_INSTALL_BASE_PACKAGES=() optional_removals=() apt_remove_args=()
    local deb_item
    for deb_item in "${packages[@]}"; do
        RRPK_INSTALL_BASE_PACKAGES+=("$(dpkg-deb -f "$deb_item" Package)")
    done
    local approved_simulation
    if grep -Eq '^(Remv |Purg )' <<< "$simulation"; then
        # A menuconfig-off optional module may still be installed at the
        # previous version. Reject any other APT removals unconditionally.
        if ! rrpk_optional_removal_plan "$source" "$simulation" optional_removals; then
            echo "APT proposes removing packages during $source installation:" >&2
            grep -E '^(Remv |Purg )' <<< "$simulation" >&2
            echo "No packages were removed. Review the list above." >&2
            exit 1
        fi
        if ! rrpk_optional_removal_confirm "$source" "${optional_removals[@]}"; then
            echo "Optional-package removal declined. No packages removed." >&2
            exit 1
        fi
        # Make every intended removal explicit in APT's install transaction,
        # rather than allowing arbitrary implicit dependency removals.
        for name in "${optional_removals[@]}"; do
            apt_remove_args+=("${name}-")
        done
        approved_simulation=$(LC_ALL=C rrpk_as_root apt-get --assume-no --no-install-recommends \
            --simulate install -- "${packages[@]}" "${apt_remove_args[@]}") || {
            echo "APT could not simulate the approved optional removal transaction." >&2
            exit 1
        }
        local -a actual_removals=()
        if ! rrpk_optional_removal_plan "$source" "$approved_simulation" actual_removals; then
            echo "APT's approved removal transaction includes unexpected packages. Stopping." >&2
            exit 1
        fi
        if [[ $(printf '%s\n' "${actual_removals[@]}" | LC_ALL=C sort -u) != \
              $(printf '%s\n' "${optional_removals[@]}" | LC_ALL=C sort -u) ]]; then
            echo "APT's removal plan changed after approval. Stopping." >&2
            exit 1
        fi
        simulation=$approved_simulation
    fi
    protected_regex=''
    case "$RRPK_SCOPE" in
        client) protected_regex='^Remv rustyrig-server([[:space:]]|$|-)' ;;
        server) protected_regex='^Remv (rustyrig-client([[:space:]]|$|-)|gmatrix([[:space:]]|$))' ;;
    esac
    # Never silently accept APT's proposed removal of RustyRig libraries
    # or applications. A scoped SDK upgrade may be temporarily inconsistent.
    if grep -Eq '^(Remv |Purg )' <<< "$simulation" && (("${#apt_remove_args[@]}" == 0)); then
        echo "Unexpected package removals proposed. Stopping before any transaction." >&2
        exit 1
    fi
    if [[ -n "$protected_regex" ]] &&
       grep -E "$protected_regex" <<< "$simulation"; then
        echo "ERROR: APT would remove installed packages from the opposite RustyRig side." >&2
        echo "Refusing to install $source. Use --all for a synchronized client/server rebuild." >&2
        exit 1
    fi
    # Also enforce no removals inside APT itself, in case the available
    # package set changes between the simulated and actual transaction.
    # Keep --no-remove for ordinary upgrades; only an explicitly approved,
    # revalidated optional-package transition permits removal.
    if (("${#apt_remove_args[@]}")); then
        rrpk_as_root apt-get install -y --no-install-recommends -- "${packages[@]}" "${apt_remove_args[@]}" || {
            echo "Approved optional-package transition failed; inspect dpkg --audit." >&2
            exit 1
        }
    elif ! rrpk_as_root apt-get install -y --no-remove --no-install-recommends -- "${packages[@]}"; then
        echo "Installation of $source returned an APT/dpkg error; inspect the package names above." >&2
        echo "Built packages remain in deb/. Check dpkg --audit before retrying." >&2
        exit 1
    fi
    # Verify the exact packages built, not just APT exit status or an older
    # installed library. Never proceed with a partially configured SDK.
    for deb in "${packages[@]}"; do
        name=$(dpkg-deb -f "$deb" Package)
        arch=$(dpkg-deb -f "$deb" Architecture)
        version=$(dpkg-deb -f "$deb" Version)
        if [[ "$arch" == all ]]; then
            query="$name"
        else
            query="$name:$arch"
        fi
        installed=$(dpkg-query -W -f='${Status} ${Version}' "$query" 2>/dev/null || true)
        if [[ "$installed" != "install ok installed $version" ]]; then
            echo "ERROR: $name:$arch $version was not fully installed. Stopping before the next source package." >&2
            printf '  Expected dpkg state: install ok installed %s\n' "$version" >&2
            printf '  Actual dpkg state:   %s\n' "${installed:-<package not found>}" >&2
            printf '  Package artifact:    %s\n' "$deb" >&2
            # Make it possible to distinguish a stale version from an
            # unpacked/half-configured package without hiding the failure.
            # Never silently force configuration or permit APT removals.
            echo "  dpkg --audit:" >&2
            rrpk_as_root dpkg --audit >&2 || true
            echo "Built packages remain in deb/. No further source packages were installed." >&2
            exit 1
        fi
    done
    audit=$(rrpk_as_root dpkg --audit)
    if [[ -n "$audit" ]]; then
        printf 'Unfinished dpkg operations after installing %s:\n%s\n' "$source" "$audit" >&2
        exit 1
    fi
    rrpk_cache_store "$x" "$cache_key" "${module_inputs[$x]}" "${debs[@]}"
    rrpk_rebuild_complete "$x" "deb.$RRPK_SCOPE"
    rrpk_note ok DONE "[$module_index/$module_total] $source: ${#debs[@]} packages ($(rrpk_duration "$((SECONDS-module_started))"))"

}

# A wave is compiled completely before installing any of its output.
# This avoids modifying shared SDKs while a compiler is using them.
# Job control gives each background build its own process group so an
# interrupted run can terminate the entire build tree, not just its shell.
declare -a wave_pids=()
rrpk_scheduler_suspended=0
rrpk_scheduler_suspend() {
    # Each build worker owns a process group (established while Bash monitor
    # mode was enabled). Freeze tee, dpkg-buildpackage, make, compilers and
    # their descendants before suspending the parent shell.
    ((rrpk_scheduler_suspended)) && return 0
    rrpk_scheduler_suspended=1
    local pid
    for pid in "${wave_pids[@]}"; do
        kill -STOP -- "-$pid" 2>/dev/null || :
    done
    # SIGSTOP cannot be ignored. The invoking shell's fg/bg operation
    # supplies SIGCONT, which triggers rrpk_scheduler_resume below.
    kill -STOP "$BASHPID"
}
rrpk_scheduler_resume() {
    ((rrpk_scheduler_suspended)) || return 0
    rrpk_scheduler_suspended=0
    local pid
    for pid in "${wave_pids[@]}"; do
        kill -CONT -- "-$pid" 2>/dev/null || :
    done
}
rrpk_scheduler_exit() {
    local status=$1 pid
    trap - EXIT
    if (("${#wave_pids[@]}")); then
        # SIGTERM does not reach stopped processes until resumed.
        rrpk_scheduler_resume
        for pid in "${wave_pids[@]}"; do
            kill -CONT -- "-$pid" 2>/dev/null || :
            kill -TERM -- "-$pid" 2>/dev/null || :
        done
        for pid in "${wave_pids[@]}"; do wait "$pid" 2>/dev/null || :; done
    fi
    rrpk_report_exit "$status"
    exit "$status"
}
trap 'rrpk_scheduler_exit "$?"' EXIT
trap 'rrpk_scheduler_exit 130' INT
trap 'rrpk_scheduler_exit 143' TERM
trap rrpk_scheduler_suspend TSTP
trap rrpk_scheduler_resume CONT
for wave in 0 1 2 3; do
    ready=()
    for x in "${selected_modules[@]}"; do
        [[ $(rrpk_schedule_wave "$x") == "$wave" ]] || continue
        module_index=$((module_index + 1))
        module_number[$x]=$module_index
        module_started_at[$x]=$SECONDS
        RRPK_REPORT_STAGE="preparing $x"
        rrpk_note step SOURCE "[$module_index/$module_total] $x"
        dir="src/$x"
        source=$(sed -n 's/^Source:[[:space:]]*//p' "$dir/debian/control" | head -n1)
        [[ -n $source && -z ${seen_source[$source]+x} ]] || { echo "Missing or duplicate Debian source name: $source" >&2; exit 1; }
        seen_source[$source]=1
        module_source[$x]=$source
        build_profiles=$(rrpk_module_build_profiles "$x")
        module_profile[$x]=$build_profiles
        # Hash actual upstream build keys rather than the preceding unrelated
        # component. Workers retain the stable SDK-header cache boundary.
        rrpk_dependency_key=""
        # A legacy recipe-only cache migration can propagate through a
        # dependency layer only if EVERY prerequisite was actually reused,
        # never if any prerequisite needed compilation or replacement.
        RRPK_CACHE_DEPENDENCIES_MIGRATABLE=1
        for dep in $(rrpk_schedule_dependencies "$x"); do
            [[ ${module_cached_safe[$dep]:-0} == 1 ]] ||
                RRPK_CACHE_DEPENDENCIES_MIGRATABLE=0
            [[ -n ${module_key[$dep]:-} ]] || { echo "Missing dependency key: $x -> $dep" >&2; exit 1; }
            if [[ $dep == librustyrig-patchbay ]]; then
                # Only exported ABI/SDK changes invalidate runtime plugin hosts.
                # Hot-swappable module implementation changes do not.
                sdk_hash=$(rrpk_patchbay_interface_key) || {
                    echo "Cannot fingerprint patchbay public headers/metadata for $x" >&2
                    echo "Check src/librustyrig-patchbay/include and debian/control." >&2
                    exit 1
                }
                [[ $sdk_hash =~ ^[0-9a-f]{64}$ ]] || {
                    echo "Invalid patchbay interface hash for $x: $sdk_hash" >&2
                    exit 1
                }
                rrpk_dependency_key+="/patchbay-api:$sdk_hash"
            elif [[ $dep == librustyrig && ( $x == rustyrig-rrbridge || $x == rustyrig-modems ) ]]; then
                sdk_hash=$(rrpk_sdk_header_key) || exit 1
                rrpk_dependency_key+="/$sdk_hash"
            else
                rrpk_dependency_key+="/${module_key[$dep]}"
            fi
        done
        inputs=$(rrpk_build_inputs "$x" "$build_profiles") || exit 1
        cache_key=$(printf '%s\n' "$inputs" | sha256sum | awk '{print $1}')
        module_key[$x]=$cache_key
        module_inputs[$x]=$inputs
        if rrpk_cache_reuse "$x" "$cache_key" "$inputs"; then
            module_cached_safe[$x]=1
            rrpk_note ok CACHED "[$module_index/$module_total] $source: ${#RRPK_REUSED_DEBS[@]} verified packages"
            current_build_debs+=("${RRPK_REUSED_DEBS[@]}")
            reused_count=$((reused_count + ${#RRPK_REUSED_DEBS[@]}))
            continue
        fi
        module_cached_safe[$x]=0
        if ! (cd "$dir" && DEB_BUILD_PROFILES="$build_profiles" dpkg-checkbuilddeps); then
            rrpk_offer_build_deps "$source" || exit 1
            if ! (cd "$dir" && DEB_BUILD_PROFILES="$build_profiles" dpkg-checkbuilddeps); then
                echo "Build dependencies for $source are still unmet after installation; stopping." >&2
                exit 1
            fi
            rrpk_note ok DEPS "Dependencies installed; continuing the current build at $source"
        fi
        rrpk_rebuild_prepare "$x" "deb.$RRPK_SCOPE"
        rm -f -- "src/${source}_"*.changes
        ready+=("$x")
    done
    (("${#ready[@]}")) || continue
    # Bound concurrency and divide compiler jobs across the current batch.
    # -j1 keeps the former serial behavior (with layer barriers).
    for ((offset=0; offset<${#ready[@]}; offset+=width)); do
        width=$(("${#ready[@]}" - offset))
        if ((width > jobs)); then width=$jobs; fi
        worker_jobs=$((jobs / width))
        wave_pids=()
        declare -A rrpk_pid_module=()
        status_dir=$(mktemp -d "$run_logs/status.XXXXXXXX")
        batch=("${ready[@]:offset:width}")
        RRPK_REPORT_STAGE="compiling dependency layer $((wave+1))"
        # Temporarily enable monitor mode so each background worker has
        # a distinct PGID. Disable it again before waiting: otherwise a
        # foreground sleep/poll can steal terminal Ctrl+Z from the scheduler.
        set -m
        for x in "${batch[@]}"; do
            rrpk_note step BUILD "[${module_number[$x]}/$module_total] $x (-j$worker_jobs; $run_logs/$x.log)"
            (
                set +m
                trap - EXIT INT TERM
                trap 'rc=$?; printf "%s\n" "$rc" > "$status_dir/$BASHPID.tmp"; mv "$status_dir/$BASHPID.tmp" "$status_dir/$BASHPID"; exit "$rc"' EXIT
                # Keep live compiler output as well as the individual log.
                # tee does not filter ANSI escapes; pipefail preserves
                # failures from either the build or the log writer.
                if [[ -t 1 && ${TERM:-dumb} != dumb && -z ${NO_COLOR+x} ]]; then
                    export CLICOLOR_FORCE=1 FORCE_COLOR=1
                fi
                (
                    rrpk_compile_module "$x" "$worker_jobs"
                ) 2>&1 | tee "$run_logs/$x.log"
            ) &
            wave_pids+=("$!")
            rrpk_pid_module[$!]=$x
        done
        set +m
        rrpk_wait_batch "$status_dir" "${wave_pids[@]}"
        wave_pids=()
    done
    # Original module order preserves runtime installation dependencies,
    # including fwdsp before the client. No compiler remains running here.
    for x in "${ready[@]}"; do
        rrpk_install_module "$x"
    done
done


# Building through tee or redirected output must never run an interactive
# server/client debconf transaction. Publish checksummed pending binaries
# instead of falsely marking an incomplete installation as successful.
if (("${#deferred_app_debs[@]}")); then
    RRPK_REPORT_STAGE="awaiting interactive server/client configuration"
    pending=$(mktemp "deb/.rrpk-deferred-install.tmp.XXXXXXXX")
    checksums=$(mktemp "deb/.rrpk-deferred-install.sha256.tmp.XXXXXXXX")
    {
        printf 'scope=%s\n' "$RRPK_SCOPE"
        printf 'config=%s\n' "$(rrpk_config_signature)"
        for x in "${selected_modules[@]}"; do
            printf 'module=%s %s\n' "$x" "$(git -C "src/$x" rev-parse HEAD)"
        done
        for module in "${deferred_app_modules[@]}"; do
            printf 'deferred-module=%s\n' "$module"
        done
        for package in "${deferred_app_debs[@]}"; do
            printf 'package=%s\n' "${package#./deb/}"
        done
        for artifact in "${current_build_debs[@]}"; do
            printf 'artifact=%s\n' "$artifact"
        done
    } > "$pending"
    (
        cd deb
        sha256sum -- "${current_build_debs[@]}"
    ) > "$checksums"
    mv -f -- "$checksums" deb/.rrpk-deferred-install.sha256
    mv -f -- "$pending" deb/.rrpk-deferred-install
    rrpk_banner restart "BUILD COMPLETE — INTERACTIVE INSTALL REQUIRED" \
        "Application packages were built, not installed." \
        "Server identity MUST be configured before its service starts." \
        "Run directly in a terminal: ./toolkit install"
    exit 0
fi

# Publish a success marker only after the *entire* selected build and all APT
# installs have succeeded. Retain only this run's .debs in deb/. last-good/
# remains the previous verified build for quick, explicit rollback.
RRPK_REPORT_STAGE="final package verification"
finalize_message=$(rrpk_finalize_debs "$PWD" "${current_build_debs[@]}")
# First-ever successful build: establish a baseline if no previous one exists.
if [[ ! -d last-good ]]; then
    rrpk_last_good_backup "$PWD"
fi
RRPK_REPORT_STAGE="package summary"
summary_paths=()
for deb in "${current_build_debs[@]}"; do
    summary_paths+=("deb/$deb")
done
rrpk_package_summary "${summary_paths[@]}"

# Publish an install-only freshness snapshot after successful build/install.
# The snapshot is deliberately absent for partial and failed builds.
snapshot=$(mktemp "deb/.rrpk-install-state.tmp.XXXXXXXX")
{
    printf 'scope=%s\n' "$RRPK_SCOPE"
    printf 'config=%s\n' "$(rrpk_config_signature)"
    printf 'rrpk=%s\n' "$(git rev-parse HEAD 2>/dev/null || echo unknown)"
    for x in "${selected_modules[@]}"; do
        printf 'module=%s %s\n' "$x" "$(git -C "src/$x" rev-parse HEAD)"
    done
} > "$snapshot"
# Dirty source trees cannot be safely represented by commit hashes.
fresh=1
for x in "${selected_modules[@]}"; do
    if [[ -n $(git -C "src/$x" status --porcelain --untracked-files=normal) ]]; then
        fresh=0
        break
    fi
done
if ((fresh)); then
    mv -f "$snapshot" deb/.rrpk-install-state
else
    rm -f "$snapshot" deb/.rrpk-install-state
fi
printf '%s\n' "$finalize_message"
echo "For regression recovery, inspect last-good/ or run ./toolkit restore."
rrpk_banner success "DEBIAN BUILD COMPLETE" \
    "Packages built: $new_count" \
    "Packages reused: $reused_count" \
    "Total verified packages: ${#current_build_debs[@]}" \
    "Output: $PWD/deb/" "Elapsed: $(rrpk_duration "$((SECONDS-build_started))")"
