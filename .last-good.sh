#!/bin/bash
# Source from build-debs.sh/reinstall-debs.sh or recovery scripts.
# One rollback snapshot: last-good/ contains validated .debs + SHA256SUMS.
# A failed/partial build never replaces this snapshot.

rrpk_last_good_read_manifest() {
    local dir=$1 manifest=$2 line filename
    RRPK_GOOD_FILES=()
    [[ -s $manifest ]] || return 1
    declare -A unique=()
    while IFS= read -r line || [[ -n $line ]]; do
        # Reject arbitrary paths and malformed checksum lines before using
        # sha256sum -c, even for a locally edited manifest.
        if [[ ! $line =~ ^[[:xdigit:]]{64}\ \ ([A-Za-z0-9][A-Za-z0-9.+_~:%-]*\.deb)$ ]]; then
            echo "Invalid rollback checksum entry: $line" >&2
            return 1
        fi
        filename=${BASH_REMATCH[1]}
        [[ ! -v unique[$filename] && -f $dir/$filename ]] || return 1
        unique[$filename]=1
        RRPK_GOOD_FILES+=("$filename")
    done < "$manifest"
    (("${#RRPK_GOOD_FILES[@]}")) || return 1
    (cd "$dir" && sha256sum --check --status -- "$manifest") || {
        echo "Rollback checksum validation failed for $dir" >&2
        return 1
    }
}

rrpk_last_good_installed() {
    # Migration path for builds predating the success manifest: back up only
    # packages that exactly match the fully installed versions/architectures.
    local dir=$1 file name version arch query installed
    RRPK_GOOD_FILES=()
    for file in "$dir"/*.deb; do
        [[ -f $file ]] || continue
        name=$(dpkg-deb -f "$file" Package 2>/dev/null) || continue
        version=$(dpkg-deb -f "$file" Version 2>/dev/null) || continue
        arch=$(dpkg-deb -f "$file" Architecture 2>/dev/null) || continue
        query=$name
        [[ $arch == all ]] || query="$name:$arch"
        installed=$(dpkg-query -W -f='${Status} ${Version}' "$query" 2>/dev/null || :)
        [[ $installed == "install ok installed $version" ]] || continue
        RRPK_GOOD_FILES+=("${file##*/}")
    done
    (("${#RRPK_GOOD_FILES[@]}"))
}

rrpk_last_good_backup() {
    local root=$1 dir="$1/deb" target="$1/last-good"
    local stage old file
    [[ -d $dir ]] || return 0
    if [[ -f $dir/.rrpk-good.sha256 ]]; then
        if ! rrpk_last_good_read_manifest "$dir" "$dir/.rrpk-good.sha256"; then
            echo "Skipping incomplete/modified deb/; existing last-good/ is unchanged." >&2
            return 0
        fi
    elif [[ ! -d $target ]]; then
        if ! rrpk_last_good_installed "$dir"; then
            echo "No verified previous build to back up yet." >&2
            return 0
        fi
        echo "Seeding last-good/ from exact currently installed Debian packages."
    else
        # A build interrupted after invalidating the manifest must never
        # replace the last verified snapshot.
        return 0
    fi
    if [[ -f $target/SHA256SUMS && -f $dir/.rrpk-good.sha256 ]] &&
       cmp -s "$dir/.rrpk-good.sha256" "$target/SHA256SUMS"; then
        return 0
    fi
    stage=$(mktemp -d "$root/.last-good.stage.XXXXXXXX")
    for file in "${RRPK_GOOD_FILES[@]}"; do
        if ! cp -p -- "$dir/$file" "$stage/$file"; then
            rm -rf -- "$stage"
            return 1
        fi
    done
    (cd "$stage" && sha256sum -- "${RRPK_GOOD_FILES[@]}" > SHA256SUMS) || {
        rm -rf -- "$stage"
        return 1
    }
    if ! rrpk_last_good_read_manifest "$stage" "$stage/SHA256SUMS"; then
        rm -rf -- "$stage"
        return 1
    fi
    old="$root/.last-good.previous.$$"
    if [[ -e $target ]]; then
        mv -- "$target" "$old" || { rm -rf -- "$stage"; return 1; }
    fi
    if ! mv -- "$stage" "$target"; then
        [[ ! -d $old ]] || mv -- "$old" "$target"
        rm -rf -- "$stage"
        return 1
    fi
    [[ ! -d $old ]] || rm -rf -- "$old"
    echo "Saved ${#RRPK_GOOD_FILES[@]} validated rollback packages in last-good/."
}

rrpk_finalize_debs() {
    local root=$1 dir="$1/deb" file name version arch manifest
    shift
    (($#)) || { echo "Refusing to mark an empty build successful." >&2; return 1; }
    declare -A keep=()
    for name in "$@"; do
        [[ $name =~ ^[A-Za-z0-9][A-Za-z0-9.+_~:%-]*\.deb$ ]] || return 1
        [[ -f $dir/$name ]] || return 1
        dpkg-deb -f "$dir/$name" Package Version Architecture >/dev/null || return 1
        keep[$name]=1
    done
    manifest=$(mktemp "$dir/.rrpk-good.sha256.tmp.XXXXXXXX") || return 1
    # A fresh manifest is only published after all component builds and
    # installations succeed and every intended package is present.
    (cd "$dir" && sha256sum -- "${!keep[@]}" > "${manifest##*/}") || {
        rm -f -- "$manifest";return 1;
    }
    if ! rrpk_last_good_read_manifest "$dir" "$manifest"; then
        rm -f -- "$manifest";return 1
    fi
    for file in "$dir"/*.deb; do
        [[ -f $file ]] || continue
        name=${file##*/}
        [[ -v keep[$name] ]] || rm -f -- "$file"
    done
    mv -f -- "$manifest" "$dir/.rrpk-good.sha256"
    echo "Build complete: kept ${#keep[@]} current .debs; removed older builds from deb/."
}
