#!/usr/bin/env bash
# Incremental Debian cache. Source after configuration; callers own the
# build/install transaction and provide rrpk_compile_module.
# Only compilation inputs belong in the key. Reporting, APT policy,
# scheduler implementation and unrelated menu choices must not flush it.

# Runtime patchbay DSP modules can be upgraded without relinking consumers.
# Only a change to the SDK-visible ABI/headers or packaging interface must
# invalidate librustyrig, rrclient and rrserver. Hash file contents, not Git
# HEAD: it covers edited tracked files and untracked headers alike.
rrpk_patchbay_interface_key() {
    local dir=src/librustyrig-patchbay path
    [[ -d $dir/include && -f $dir/debian/control ]] || return 1
    (
        cd "$dir" || exit 1
        { find include -type f -print0
          for path in debian/control debian/*.symbols pkgconfig/*.pc.in \
                      pkgconfig/*.pc .version; do
              if [[ -f $path ]]; then
                  printf '%s\0' "$path"
              fi
          done
        } | LC_ALL=C sort -zu |
        while IFS= read -r -d '' path; do
            printf '%s\0' "$path"
            sha256sum -- "$path" || exit 1
        done
    ) | sha256sum | awk '{print $1}'
}

rrpk_build_inputs() {
    local module=$1 profiles=$2 options
    options=$(sed -E 's/(^|[[:space:]])parallel=[^[:space:]]+//g' \
        <<< "${DEB_BUILD_OPTIONS:-}" | xargs) || return
    printf '%s\n' "schema=rrpk-package-cache-v4" "module=$module" \
        "dependencies=$rrpk_dependency_key" "profiles=$profiles" \
        "arch=$(dpkg --print-architecture)" "options=$options" \
        "requested-revision=${RRPK_BUILD_REVISION:-local}" "CFLAGS=${CFLAGS:-}" \
        "CPPFLAGS=${CPPFLAGS:-}" "CXXFLAGS=${CXXFLAGS:-}" "LDFLAGS=${LDFLAGS:-}" \
        "compiler=$(gcc -dumpfullversion -dumpversion 2>/dev/null || true)"
    if [[ $module == rustyrig-modems ]]; then
        printf 'sstv=%s\n' "$WITH_SSTV"
    fi
    # Do not hash the entire build-driver shell function: a GTK-only
    # argument change must not rebuild all shared libraries. Explicitly
    # version the generic packaging contract; bump when it materially changes.
    printf 'recipe=rrpk-deb-incremental-v2\n'
    if [[ $module == rustyrig-client ]]; then
        printf 'client-opt-notify=%s\n' "${RRPK_CFG_OPT_NOTIFY:-0}"
    fi
    local head dirty submodules
    head=$(git -C "src/$module" rev-parse HEAD) || return
    dirty=$(git -C "src/$module" diff --binary HEAD -- | sha256sum | awk '{print $1}') || return
    submodules=$(git -C "src/$module" submodule status --recursive |
        sed -E 's/ \([^)]*\)$//' | sha256sum | awk '{print $1}') || return
    printf '%s\n' "source=$head" "tracked-diff=$dirty" "submodules=$submodules"
}

rrpk_cache_miss() {
    rrpk_note step MISS "$1: $2"
    return 1
}

rrpk_cache_reuse() {
    local module=$1 wanted=$2 inputs=$3 file name version arch query installed hash key path untracked
    local cache="deb/.rrpk-build-cache/$module" changes legacy_recipe=0
    local -a reused=() restore=()
    RRPK_REUSED_DEBS=()
    RRPK_CACHE_REUSED=0
    if [[ ${RRPK_FORCE_REBUILD:-0} == 1 ]]; then
        rrpk_cache_miss "$module" 'explicit reinstall requires fresh compilation'
        return 1
    fi
    if [[ -e .rrpk-build-state/$module.pending ]]; then
        rrpk_cache_miss "$module" 'explicit rebuild pending'; return 1
    fi
    if [[ ! -s $cache ]]; then
        rrpk_cache_miss "$module" 'no successful build record'; return 1
    fi
    IFS= read -r key < "$cache" || return 1
    if [[ $key != "$wanted" ]]; then
        # One-time migration: old recipe hashes included client-specific
        # details for all packages. Reuse only installed, checksum-verified
        # shared-library artifacts with otherwise byte-identical inputs.
        case "$module" in
            librustyaxe|librrprotocol|librustyrig|librustyrig-patchbay|callsign-lookup)
                if [[ -f $cache.inputs ]] &&
                   grep -Eq '^recipe=[0-9a-f]{64}$' "$cache.inputs" &&
                   { cmp -s <(sed '/^recipe=/d' "$cache.inputs") \
                              <(sed '/^recipe=/d' <<< "$inputs") ||
                     { [[ ${RRPK_CACHE_DEPENDENCIES_MIGRATABLE:-0} == 1 ]] &&
                       cmp -s <(sed -e '/^recipe=/d' -e '/^dependencies=/d' "$cache.inputs") \
                              <(sed -e '/^recipe=/d' -e '/^dependencies=/d' <<< "$inputs"); }; }; then
                    legacy_recipe=1
                fi ;;
        esac
        if (( ! legacy_recipe )); then
            if [[ -f $cache.inputs ]]; then
                changes=$(diff -u "$cache.inputs" <(printf '%s\n' "$inputs") |
                    sed -nE 's/^\+([^+=]+)=.*/\1/p' | paste -sd, -) || :
                rrpk_cache_miss "$module" "changed build inputs: ${changes:-fingerprint}"
            else
                rrpk_cache_miss "$module" 'old cache schema or changed build inputs'
            fi
            return 1
        fi
    fi
    # Do not ignore actual untracked build inputs. Report the first path
    # rather than hiding it or silently recompiling the whole collection.
    untracked=$(git -C "src/$module" ls-files --others --exclude-standard |
        grep -E '(^debian/|(^|/)(Makefile|GNUmakefile|CMakeLists.txt|meson.build)$|\.(c|h|cc|cpp|S|mk|in|pl|pm|sh|py|rs|go|proto|json|yaml|yml)$)' || true)
    if [[ -n $untracked ]]; then
        rrpk_cache_miss "$module" "untracked build input: ${untracked%%$'\n'*}"; return 1
    fi
    while read -r hash file; do
        if [[ ! $hash =~ ^[0-9a-f]{64}$ ||
              ! $file =~ ^[A-Za-z0-9][A-Za-z0-9.+_~:%-]*\.deb$ ]]; then
            rrpk_cache_miss "$module" 'invalid checksum manifest'; return 1
        fi
        path="deb/$file"
        if [[ ! -f $path ]]; then
            path="deb/.rrpk-build-cache/artifacts/$module/$file"
            if [[ ! -f $path ]]; then
                rrpk_cache_miss "$module" "missing artifact: $file"; return 1
            fi
            restore+=("$file")
        fi
        if ! printf '%s  %s\n' "$hash" "$path" | sha256sum --check --status; then
            rrpk_cache_miss "$module" "checksum mismatch: $file"; return 1
        fi
        name=$(dpkg-deb -f "$path" Package 2>/dev/null) || return 1
        version=$(dpkg-deb -f "$path" Version 2>/dev/null) || return 1
        arch=$(dpkg-deb -f "$path" Architecture 2>/dev/null) || return 1
        if ! rrpk_scope_package "$name"; then
            rrpk_cache_miss "$module" "package outside selected scope: $name"; return 1
        fi
        if [[ $name == *-dbgsym ]] && ((!RRPK_CFG_DEBUG_SYMBOLS)); then
            reused+=("$file")
            continue
        fi
        if rrpk_audio_package_selected "$name" ||
           [[ $name == rustyrig-fwdsp && $RRPK_SCOPE != client ]]; then
            query=$name
            [[ $arch == all ]] || query="$name:$arch"
            installed=$(dpkg-query -W -f='${Status} ${Version}' "$query" 2>/dev/null || true)
            if [[ $installed != "install ok installed $version" ]]; then
                rrpk_cache_miss "$module" "$query expected $version; dpkg: ${installed:-not installed}"
                return 1
            fi
        fi
        reused+=("$file")
    done < <(tail -n +2 "$cache")
    if (( ! ${#reused[@]} )); then
        rrpk_cache_miss "$module" 'empty artifact manifest'; return 1
    fi
    # The public deb/ directory only contains the current selection.
    # Restore verified artifacts from the private per-source cache if a
    # preceding --package build pruned them. Copy, not hardlink: changing
    # a public package must never mutate the private verified copy.
    for file in "${restore[@]}"; do
        cp --reflink=auto -- "deb/.rrpk-build-cache/artifacts/$module/$file" "deb/$file" || return
    done
    RRPK_REUSED_DEBS=("${reused[@]}")
    RRPK_CACHE_REUSED=1
    if ((legacy_recipe)); then
        # All existing artifact, dpkg and dirty-tree validation passed.
        local migration
        migration=$(mktemp "$cache.migrate.XXXXXX") || return 1
        { printf '%s\n' "$wanted"; tail -n +2 "$cache"; } > "$migration" || return 1
        mv -f -- "$migration" "$cache" || return 1
        printf '%s\n' "$inputs" > "$cache.inputs" || return 1
        rrpk_note ok CACHED "$module: retained verified artifacts (recipe key migration)"
    fi
}

rrpk_cache_store() {
    local module=$1 wanted=$2 inputs=$3 tmp stage file cache="deb/.rrpk-build-cache"
    shift 3
    mkdir -p "$cache/artifacts" || return
    stage=$(mktemp -d "$cache/artifacts/.$module.XXXXXXXX") || return
    tmp=$(mktemp "$cache/.$module.XXXXXXXX") || { rm -rf -- "$stage"; return 1; }
    for file in "$@"; do
        if ! cp --reflink=auto -- "deb/$file" "$stage/$file"; then
            rm -rf -- "$stage"; rm -f -- "$tmp"; return 1
        fi
    done
    {
        printf '%s\n' "$wanted"
        (cd "$stage" && sha256sum -- "$@")
    } > "$tmp" || { rm -rf -- "$stage"; rm -f -- "$tmp"; return 1; }
    # Publish the manifest last. An interrupted replacement is a safe miss,
    # never an acknowledgement of an unverified package set.
    rm -rf -- "$cache/artifacts/$module" || return
    mv -- "$stage" "$cache/artifacts/$module" || return
    printf '%s\n' "$inputs" > "$tmp.inputs" || return
    mv -f -- "$tmp.inputs" "$cache/$module.inputs" || return
    mv -f -- "$tmp" "$cache/$module"
}
