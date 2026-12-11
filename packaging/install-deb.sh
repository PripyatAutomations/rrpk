#!/usr/bin/env bash
# Install a verified, source-matched rrpk package set, or rebuild it.
set -euo pipefail
cd "$(dirname "$0")/.."
. .package-scope.sh
. .last-good.sh
rrpk_scope_parse "$@" || { rc=$?; [[ $rc == 10 ]] && exit 0; exit "$rc"; }
rrpk_config_require_buildable || exit $?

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
                packages+=("./deb/$f")
            done
            if ((EUID == 0)); then
                apt=(apt-get)
            else
                apt=(sudo apt-get)
            fi
            # Simulate first, and reject any removal (even same-family).
            if ! simulation=$(LC_ALL=C "${apt[@]}" --assume-no --no-install-recommends --simulate install -- "${packages[@]}"); then
                echo "APT cannot resolve the cached packages; no installation attempted." >&2
                exit 1
            fi
            if grep -Eq '^(Remv |Purg )' <<< "$simulation"; then
                echo "APT proposes removing packages; no installation attempted:" >&2
                grep -E '^(Remv |Purg )' <<< "$simulation" >&2
                echo "Review the conflict; ./toolkit.sh uninstall --all then ./toolkit.sh install --all may help." >&2
                exit 1
            fi
            "${apt[@]}" install -y --no-remove --no-install-recommends -- "${packages[@]}"
            exit $?
            ;;
    esac
else
    echo "No complete, checksum-verified packages matching the current sources; rebuilding." >&2
fi
exec ./packaging/build-debs.sh "$@"
