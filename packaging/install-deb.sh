#!/usr/bin/env bash
# Install a verified, source-matched rrpk package set, or rebuild it.
set -euo pipefail
cd "$(dirname "$0")/.."
. .package-scope.sh
. .last-good.sh
. ./packaging/rebuild-state.sh
. ./packaging/debconf-gate.sh
. ./packaging/optional-removals.sh
rrpk_scope_parse "$@" || { rc=$?; [[ $rc == 10 ]] && exit 0; exit "$rc"; }
rrpk_config_require_buildable || exit $?

# Allow only old version-locked debug symbols belonging to binaries in the
# verified .deb set, and ALWAYS ask before removing any installed package.
rrpk_install_dbgsym_plan() {
    local simulation=$1
    local -n selected_debs=$2
    local -n removal_args=$3
    local pkg
    RRPK_INSTALL_BASE_PACKAGES=()
    for pkg in "${selected_debs[@]}"; do
        RRPK_INSTALL_BASE_PACKAGES+=("$(dpkg-deb -f "$pkg" Package)") || return 1
    done
    local -a proposed=()
    rrpk_dbgsym_only_plan "$simulation" proposed || return 1
    removal_args=()
    if (("${#proposed[@]}")); then
        rrpk_optional_removal_confirm "the selected RustyRig packages" "${proposed[@]}" || return 1
        for pkg in "${proposed[@]}"; do
            removal_args+=("${pkg}-")
        done
    fi
}
rrpk_install_dbgsym_recheck() {
    local -n candidate_debs=$1
    local -n removal_args=$2
    local -n apt_binary=$3
    (("${#removal_args[@]}")) || return 0
    local planned actual name
    planned=$(LC_ALL=C "${apt_binary[@]}" --assume-no --no-install-recommends --simulate install -- \
              "${candidate_debs[@]}" "${removal_args[@]}") || return 1
    local -a actual_removals=()
    rrpk_dbgsym_only_plan "$planned" actual_removals || return 1
    local -a expected=()
    for name in "${removal_args[@]}"; do expected+=("${name%-}"); done
    [[ $(printf '%s\\n' "${actual_removals[@]}" | LC_ALL=C sort -u) == \
       $(printf '%s\\n' "${expected[@]}" | LC_ALL=C sort -u) ]]
}

fresh_debs() {
    local line mod sha name arch f
    [[ -s deb/.rrpk-install-state && -s deb/.rrpk-good.sha256 ]] || return 1
    grep -Fxq "scope=$RRPK_SCOPE" deb/.rrpk-install-state || return 1
    grep -Fxq "config=$(rrpk_config_signature)" deb/.rrpk-install-state || return 1
    grep -Fxq "rrpk=$(git rev-parse HEAD 2>/dev/null)" deb/.rrpk-install-state || return 1
    rrpk_last_good_read_manifest deb deb/.rrpk-good.sha256 || return 1
    local count=0
    while IFS= read -r line; do
        case "$line" in
            scope=*|config=*|rrpk=*) ;;
            module=*)
                mod=${line#module=}
                sha=${mod#* }
                mod=${mod%% *}
                [[ $mod =~ ^[A-Za-z0-9_-]+$ && -d src/$mod ]] || return 1
                [[ $(git -C "src/$mod" rev-parse HEAD 2>/dev/null) == "$sha" ]] || return 1
                [[ -z $(git -C "src/$mod" status --porcelain --untracked-files=normal) ]] || return 1
                [[ ! -e .rrpk-build-state/$mod.pending ]] || return 1
                count=$((count+1))
                ;;
            *) return 1 ;;
        esac
    done < deb/.rrpk-install-state
    ((count)) || return 1
    for f in "${RRPK_GOOD_FILES[@]}"; do
        name=$(dpkg-deb -f "deb/$f" Package) || return 1
        arch=$(dpkg-deb -f "deb/$f" Architecture) || return 1
        rrpk_scope_package "$name" || return 1
        [[ $arch == all || $arch == "$(dpkg --print-architecture)" ]] || return 1
    done
}

# A redirected build stops before installing the debconf-driven application
# packages. This is a distinct state from a fully installed/verified build.
# Never silently rebuild a pending set: install exactly the binaries recorded.
if [[ -e deb/.rrpk-deferred-install ]]; then
    if [[ ! -t 0 || ! -t 1 || ! -t 2 ]] && rrpk_server_needs_debconf; then
        echo "First-time server configuration requires an interactive terminal." >&2
        echo "Run ./toolkit install directly, without tee or redirection." >&2
        exit 2
    fi
    [[ -s deb/.rrpk-deferred-install.sha256 ]] || {
        echo "Missing pending-install checksums; refusing unverified packages." >&2
        exit 1
    }
    pending_scope='' pending_config=''
    packages=()
    artifacts=()
    deferred_modules=()
    module_count=0
    while IFS= read -r line; do
        case "$line" in
            scope=*) pending_scope=${line#scope=} ;;
            config=*) pending_config=${line#config=} ;;
            module=*)
                details=${line#module=}
                mod=${details%% *}
                sha=${details#* }
                [[ $details == *' '* && $mod =~ ^[a-zA-Z0-9_-]+$ &&
                   $sha =~ ^[a-f0-9]{40}$ &&
                   -d src/$mod &&
                   $(git -C "src/$mod" rev-parse HEAD) == "$sha" &&
                   -z $(git -C "src/$mod" status --porcelain --untracked-files=normal) ]] || {
                    echo "Source tree changed since the deferred build: $mod" >&2
                    exit 1
                }
                module_count=$((module_count+1))
                ;;
            deferred-module=*)
                mod=${line#deferred-module=}
                [[ $mod == rustyrig-rrserver || $mod == rustyrig-client ]] || {
                    echo "Invalid deferred module $mod" >&2; exit 1;
                }
                deferred_modules+=("$mod")
                ;;
            package=*)
                name=${line#package=}
                [[ $name =~ ^[A-Za-z0-9][A-Za-z0-9.+_~:%-]*\.deb$ && -f deb/$name ]] || {
                    echo "Invalid or missing deferred package: $name" >&2; exit 1;
                }
                # Historical deferred manifests can list optional dbgsym DEBs.
                # Keep their checksums/provenance, but never install by default.
                if [[ $(dpkg-deb -f "deb/$name" Package) != *-dbgsym ]] ||
                   ((RRPK_CFG_DEBUG_SYMBOLS)); then
                    packages+=("./deb/$name")
                fi
                ;;
            artifact=*)
                name=${line#artifact=}
                [[ $name =~ ^[A-Za-z0-9][A-Za-z0-9.+_~:%-]*\.deb$ && -f deb/$name ]] || {
                    echo "Invalid or missing built artifact: $name" >&2; exit 1;
                }
                artifacts+=("$name")
                ;;
            *) echo "Invalid pending install entry" >&2; exit 1 ;;
        esac
    done < deb/.rrpk-deferred-install
    [[ $pending_scope == "$RRPK_SCOPE" &&
       $pending_config == "$(rrpk_config_signature)" ]] &&
       ((module_count && ${#packages[@]} && ${#artifacts[@]} && ${#deferred_modules[@]})) || {
        echo "Pending install selection differs from the current build configuration." >&2
        exit 1
    }
    (cd deb && sha256sum --check --status .rrpk-deferred-install.sha256) || {
        echo "Deferred package checksum mismatch. Refusing installation." >&2
        exit 1
    }
    for package in "${packages[@]}"; do
        name=$(dpkg-deb -f "$package" Package) || exit 1
        arch=$(dpkg-deb -f "$package" Architecture) || exit 1
        rrpk_scope_package "$name" || exit 1
        [[ $arch == all || $arch == "$(dpkg --print-architecture)" ]] || exit 1
    done
    if ((EUID == 0)); then apt=(apt-get); root=(); else apt=(sudo apt-get); root=(sudo); fi
    # APT's dependency preflight must be safe before starting debconf.
    simulation=$(LC_ALL=C "${apt[@]}" --assume-no --no-install-recommends --simulate install -- "${packages[@]}") || {
        echo "APT cannot resolve the pending package set. No installation attempted." >&2; exit 1;
    }
    cleanup=()
    rrpk_install_dbgsym_plan "$simulation" packages cleanup || {
        echo "Deferred installation cancelled; no packages removed." >&2
        exit 1
    }
    rrpk_install_dbgsym_recheck packages cleanup apt || {
        echo "APT's removal plan changed; deferred installation cancelled." >&2
        exit 1
    }
    server_package=''
    for package in "${packages[@]}"; do
        if [[ $(dpkg-deb -f "$package" Package) == rustyrig-server ]]; then
            server_package=$package
            break
        fi
    done
    # Preconfigure from the local .deb when the Debian helper is installed.
    # On many distributions /usr/sbin is missing from ordinary user PATH.
    # The server postinst independently rejects a fresh unconfigured identity
    # before DB creation or service activation even if debconf is unavailable.
    if [[ -n $server_package ]] && rrpk_server_needs_debconf; then
        dpkg_preconfigure=$(command -v dpkg-preconfigure || true)
        if [[ -z $dpkg_preconfigure && -x /usr/sbin/dpkg-preconfigure ]]; then
            dpkg_preconfigure=/usr/sbin/dpkg-preconfigure
        fi
        if [[ -n $dpkg_preconfigure ]]; then
            echo "Collecting rrserver identity and service settings before unpacking."
            "${root[@]}" env DEBIAN_FRONTEND=readline "$dpkg_preconfigure" --frontend=readline "$server_package" || {
                echo "Server debconf configuration failed. Nothing was installed." >&2; exit 1;
            }
        else
            echo "dpkg-preconfigure unavailable; APT will run debconf during installation."
            echo "rrserver will not bootstrap or start without a configured identity."
        fi
    fi
    frontend=readline
    if [[ ! -t 0 || ! -t 1 || ! -t 2 ]]; then frontend=noninteractive; fi
    if (("${#cleanup[@]}")); then
        "${root[@]}" env DEBIAN_FRONTEND="$frontend" apt-get install -y --no-install-recommends -- "${packages[@]}" "${cleanup[@]}"
    else
        "${root[@]}" env DEBIAN_FRONTEND="$frontend" apt-get install -y --no-remove --no-install-recommends -- "${packages[@]}"
    fi
    for package in "${packages[@]}"; do
        name=$(dpkg-deb -f "$package" Package)
        arch=$(dpkg-deb -f "$package" Architecture)
        version=$(dpkg-deb -f "$package" Version)
        query=$name
        [[ $arch == all ]] || query="$name:$arch"
        [[ $(dpkg-query -W -f='${Status} ${Version}' "$query" 2>/dev/null || true) == "install ok installed $version" ]] || {
            echo "Package not fully configured: $name ($version)" >&2; exit 1;
        }
    done
    [[ -z $("${root[@]}" dpkg --audit) ]] || {
        echo "dpkg reports unfinished configuration. Run dpkg --audit." >&2; exit 1;
    }
    for mod in "${deferred_modules[@]}"; do
        rrpk_rebuild_complete "$mod" "deb.$RRPK_SCOPE"
    done
    rrpk_finalize_debs "$PWD" "${artifacts[@]}"
    # Publish freshness only when no source checkout changed since the
    # saved build and the complete set was configured successfully.
    snapshot=$(mktemp "deb/.rrpk-install-state.tmp.XXXXXXXX")
    {
        printf 'scope=%s\n' "$RRPK_SCOPE"
        printf 'config=%s\n' "$(rrpk_config_signature)"
        printf 'rrpk=%s\n' "$(git rev-parse HEAD 2>/dev/null || echo unknown)"
        grep '^module=' deb/.rrpk-deferred-install
    } > "$snapshot"
    mv -f -- "$snapshot" deb/.rrpk-install-state
    rm -f -- deb/.rrpk-deferred-install deb/.rrpk-deferred-install.sha256
    echo "Deferred application installation complete; verified packages recorded."
    exit 0
fi

# Explicit source selection must not install a cached package set from
# a different collection before resolving the requested remote channel.
if [[ -z $RRPK_REF_MODE ]] && fresh_debs; then
    printf 'Found %d verified packages matching recorded source revisions.\n' "${#RRPK_GOOD_FILES[@]}"
    if [[ -t 0 ]]; then
        read -r -p "Install existing packages instead of rebuilding? [Y/n] " answer
    else
        answer=n
        echo "Non-interactive input: rebuilding (no reuse confirmation)." >&2
    fi
    case "$answer" in
        ''|y|Y|yes|YES)
            packages=()
            for f in "${RRPK_GOOD_FILES[@]}"; do
                # Old cached bundles may include exact-version debug packages.
                if [[ $(dpkg-deb -f "deb/$f" Package) == *-dbgsym ]] &&
                   ((!RRPK_CFG_DEBUG_SYMBOLS)); then
                    continue
                fi
                packages+=("./deb/$f")
            done
            (("${#packages[@]}")) || {
                echo "No installable non-dbgsym packages in verified cache." >&2
                exit 1
            }
            if ((EUID == 0)); then
                apt=(apt-get)
            else
                apt=(sudo apt-get)
            fi
            # Simulate first; approve only version-locked stale debug symbols.
            if ! simulation=$(LC_ALL=C "${apt[@]}" --assume-no --no-install-recommends --simulate install -- "${packages[@]}"); then
                echo "APT cannot resolve the cached packages; no installation attempted." >&2
                exit 1
            fi
            cleanup=()
            rrpk_install_dbgsym_plan "$simulation" packages cleanup || {
                echo "Cached installation cancelled; no packages removed." >&2
                exit 1
            }
            rrpk_install_dbgsym_recheck packages cleanup apt || {
                echo "APT's removal plan changed; cached installation cancelled." >&2
                exit 1
            }
            if (("${#cleanup[@]}")); then
                "${apt[@]}" install -y --no-install-recommends -- "${packages[@]}" "${cleanup[@]}"
            else
                "${apt[@]}" install -y --no-remove --no-install-recommends -- "${packages[@]}"
            fi
            exit $?
            ;;
    esac
else
    echo "No complete, checksum-verified packages matching the current sources; rebuilding." >&2
fi
exec ./packaging/build-debs.sh "$@"
