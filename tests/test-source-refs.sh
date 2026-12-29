#!/usr/bin/env bash
# No network, packages, sudo or user's source checkouts are needed.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# Development follows each project's remote default branch (not staging).
for module in librustyaxe librustyrig-patchbay librrprotocol callsign-lookup librustyrig \
              rustyrig-rrserver rustyrig-client rustyrig-rrbridge \
              rustyrig-modems rustyrig-modems-gpl3 rustyrig-testdata; do
    grep -Fxq "$module default -" "$root/collections/dev.refs" || {
        echo "dev must track the default branch for $module" >&2
        exit 1
    }
done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=rrpk GIT_AUTHOR_EMAIL=rrpk@example.invalid
export GIT_COMMITTER_NAME=$GIT_AUTHOR_NAME GIT_COMMITTER_EMAIL=$GIT_AUTHOR_EMAIL
export GIT_TERMINAL_PROMPT=0
export GIT_ALLOW_PROTOCOL=file
mkdir -p "$tmp/work/src" "$tmp/work/scripts" "$tmp/work/collections" "$tmp/work/packaging"
cp "$root/.package-scope.sh" "$tmp/work/"
cp "$root/packaging/build-config.sh" "$tmp/work/packaging/"
cp "$root/scripts/source-refs.sh" "$root/scripts/source-collection-defs.sh" \
   "$root/scripts/source-git-safety.sh" "$root/scripts/source-sync.sh" \
   "$root/scripts/collections.sh" "$tmp/work/scripts/"
cat > "$tmp/work/.modules" <<'EOF'
BUILD="librustyaxe rustyrig-fw librrprotocol"
OPTIONAL_BUILD=""
TESTDATA_BUILD=""
SOURCES="$BUILD"
rrpk_selected_sources() { printf '%s\n' "$SOURCES"; }
EOF
for module in librustyaxe rustyrig-fw librrprotocol; do
    default=main
    [[ $module != librrprotocol ]] || default=master
    git init -q -b "$default" "$tmp/$module"
    git -C "$tmp/$module" commit -q --allow-empty -m baseline
    git -C "$tmp/$module" tag v1
    git -C "$tmp/$module" commit -q --allow-empty -m default-tip
    if [[ $module != librrprotocol ]]; then
        git -C "$tmp/$module" switch -q -c semantic-actions
        git -C "$tmp/$module" commit -q --allow-empty -m feature
        if [[ $module == librustyaxe ]]; then
            git -C "$tmp/$module" switch -q -c v1.2-pre
            git -C "$tmp/$module" commit -q --allow-empty -m staging
        fi
        git -C "$tmp/$module" switch -q "$default"
    fi
    git clone -q --depth=1 "file://$tmp/$module" "$tmp/work/src/$module"
done
cd "$tmp/work"
. .modules
. .package-scope.sh
. scripts/source-refs.sh
branch() { git -C "src/$1" branch --show-current; }
sha() { git -C "src/$1" rev-parse HEAD; }
select_refs() { rrpk_scope_parse "$@" && rrpk_select_refs; }
reject() {
    if "$@"; then
        echo "Expected failure: $*" >&2
        exit 1
    fi
}
original=$(sha librustyaxe)
rrpk_scope_parse -b semantic-actions -j8
[[ $RRPK_BUILD_JOBS == 8 && $RRPK_REF_MODE == branch && $RRPK_REF_VALUE == semantic-actions ]]
reject rrpk_scope_parse -b semantic-actions -t v1
reject rrpk_scope_parse -b
reject rrpk_scope_parse --tag=
select_refs -b semantic-actions
[[ $(branch librustyaxe) == semantic-actions && $(branch rustyrig-fw) == semantic-actions ]]
[[ $(branch librrprotocol) == master && $(sha librustyaxe) != "$original" ]]
[[ -f .rrpk-build-state/librrprotocol.pending ]]
[[ $(git -C src/librustyaxe rev-parse --abbrev-ref '@{upstream}') == origin/semantic-actions ]]
# A no-op selection must not invalidate a previously completed build.
rm -f .rrpk-build-state/*.pending
select_refs -b semantic-actions
[[ ! -e .rrpk-build-state/librustyaxe.pending ]]
feature=$(sha librustyaxe)
# Explicit mixed refs and exact snapshot management.
bash scripts/collections.sh set mixed librustyaxe branch semantic-actions
bash scripts/collections.sh set mixed rustyrig-fw tag v1
bash scripts/collections.sh set mixed librrprotocol default
select_refs -c mixed
[[ $(sha librustyaxe) == "$feature" && -z $(branch rustyrig-fw) ]]
[[ $(sha rustyrig-fw) == "$(git -C "$tmp/rustyrig-fw" rev-parse v1)" ]]
bash scripts/collections.sh save pinned
bash scripts/collections.sh list
bash scripts/collections.sh show pinned
bash scripts/collections.sh status
select_refs --default-refs
[[ $(branch librustyaxe) == main && $(branch rustyrig-fw) == main ]]
select_refs -c pinned
[[ -z $(branch librustyaxe) && $(sha librustyaxe) == "$feature" ]]
# A moving dev collection must advance with upstream main/master, even if
# source checkouts currently point at an old tag or staging branch.
cat > collections/dev.refs <<'EOF'
librustyaxe default -
rustyrig-fw default -
librrprotocol default -
EOF
# Old user-local dev pins must not override the canonical moving alias.
printf 'librustyaxe commit %s\n' "$original" > .rrpk-collections/dev.refs
[[ $(rrpk_collection_file dev) == collections/dev.refs ]]
select_refs -c dev
[[ $(branch librustyaxe) == main && $(branch rustyrig-fw) == main ]]
[[ $(branch librrprotocol) == master ]]
rm -f .rrpk-build-state/*.pending
git -C "$tmp/librustyaxe" switch -q main
git -C "$tmp/librustyaxe" commit -q --allow-empty -m "new development changes"
next_dev=$(git -C "$tmp/librustyaxe" rev-parse HEAD)
select_refs -c dev
[[ $(sha librustyaxe) == "$next_dev" ]]
[[ -f .rrpk-build-state/librustyaxe.pending ]]
# Immutable snapshots must still remain exactly pinned.
select_refs -c pinned
[[ -z $(branch librustyaxe) && $(sha librustyaxe) == "$feature" ]]
select_refs -t v1
for module in $BUILD; do
    [[ -z $(branch "$module") ]]
    [[ $(sha "$module") == "$(git -C "$tmp/$module" rev-parse v1)" ]]
done
# Generated packaging files must not prevent switching even when an old
# branch has no .gitignore. User exclusions must survive repeated selection.
mkdir -p src/rustyrig-fw/debian/rustyrig-server/DEBIAN \
         src/rustyrig-fw/debian/.debhelper src/rustyrig-fw/.pc
touch src/rustyrig-fw/debian/rustyrig-server/DEBIAN/control \
      src/rustyrig-fw/debian/.debhelper/generated \
      src/rustyrig-fw/debian/files src/rustyrig-fw/debian/files.new \
      src/rustyrig-fw/debian/rustyrig-server.substvars \
      src/rustyrig-fw/debian/rustyrig-server.postinst.debhelper \
      src/rustyrig-fw/.pc/applied-patches src/rustyrig-fw/test.deb
printf '\n/local-user-file\n' >> src/rustyrig-fw/.git/info/exclude
touch src/rustyrig-fw/local-user-file
select_refs --default-refs
[[ -z $(git -C src/rustyrig-fw status --porcelain) ]]
[[ -f src/rustyrig-fw/debian/rustyrig-server/DEBIAN/control ]]
before_exclude=$(git -C src/rustyrig-fw hash-object .git/info/exclude)
select_refs -t v1
[[ $(git -C src/rustyrig-fw hash-object .git/info/exclude) == "$before_exclude" ]]
# Source packaging metadata is not an artifact.
touch src/rustyrig-fw/debian/rustyrig-server.install
reject select_refs --default-refs
rm src/rustyrig-fw/debian/rustyrig-server.install
# Even a tracked file matching an artifact pattern must block switching.
git -C src/rustyrig-fw add -f debian/files
printf 'tracked edit\n' > src/rustyrig-fw/debian/files
reject select_refs --default-refs
git -C src/rustyrig-fw reset -q HEAD -- debian/files

# Failure must occur before changing any existing HEAD.
before=$(sha librustyaxe)
touch src/rustyrig-fw/untracked
reject select_refs --default-refs
[[ $(sha librustyaxe) == "$before" && -z $(branch librustyaxe) ]]
rm src/rustyrig-fw/untracked
reject select_refs -b nonexistent
[[ $(sha librustyaxe) == "$before" ]]
reject select_refs -t nonexistent
[[ $(sha librustyaxe) == "$before" ]]
bash scripts/collections.sh set missing rustyrig-fw branch nonexistent
reject select_refs -c missing
[[ $(sha librustyaxe) == "$before" ]]
# No reset of an unpushed branch, even if it is not currently checked out.
select_refs --default-refs
git -C src/rustyrig-fw commit -q --allow-empty -m local-only
local_tip=$(sha rustyrig-fw)
git -C src/rustyrig-fw switch -q semantic-actions
reject select_refs --default-refs
[[ $(git -C src/rustyrig-fw rev-parse main) == "$local_tip" ]]
[[ $(branch rustyrig-fw) == semantic-actions ]]
bash scripts/collections.sh delete pinned
[[ ! -e .rrpk-collections/pinned.refs ]]
# A historical librustyrig revision need not know the FWDSP worker yet.
git init -q -b main "$tmp/work/src/librustyrig"
git -C src/librustyrig commit -q --allow-empty -m baseline
touch src/librustyrig/fwdsp-worker src/librustyrig/libfwdspmgr.so.0
rrpk_debian_excludes src/librustyrig
[[ -z $(git -C src/librustyrig status --porcelain) ]]
[[ -f src/librustyrig/fwdsp-worker ]]
touch src/librustyrig/source.c
[[ $(git -C src/librustyrig status --porcelain) == '?? source.c' ]]
# Old checkouts must also tolerate generated MIDI and downloaded fonts.
mkdir -p src/librustyrig/midi
touch src/librustyrig/midi/rrmidi-monitor src/librustyrig/midi/rrmidi-monitor.exe \
      src/librustyrig/midi/rrmidi-winmm.dll src/librustyrig/midi/rrmidi-coremidi.dylib \
      src/librustyrig/midi/rrmidi-alsa.so
rrpk_debian_excludes src/librustyrig
[[ $(git -C src/librustyrig status --porcelain --untracked-files=all) == '?? source.c' ]]
[[ -f src/librustyrig/midi/rrmidi-monitor ]]

git init -q -b main src/rustyrig-client
git -C src/rustyrig-client commit -q --allow-empty -m baseline
mkdir -p src/rustyrig-client/packaging/fonts/{cache,prepared}
touch src/rustyrig-client/packaging/fonts/cache/font.zip \
      src/rustyrig-client/packaging/fonts/prepared/font.ttf \
      src/rustyrig-client/packaging/fonts/prepared/font-OFL.txt
rrpk_debian_excludes src/rustyrig-client
[[ -z $(git -C src/rustyrig-client status --porcelain --untracked-files=all) ]]
[[ -f src/rustyrig-client/packaging/fonts/prepared/font.ttf ]]
touch src/rustyrig-client/packaging/fonts/source-license.txt
[[ $(git -C src/rustyrig-client status --porcelain --untracked-files=all) == '?? packaging/fonts/source-license.txt' ]]
# Recover a missed nested ignore rule from the destination commit.
git init -q -b main src/preflight
git -C src/preflight commit -q --allow-empty -m baseline
old=$(git -C src/preflight rev-parse HEAD)
mkdir -p src/preflight/tools
printf '/cache/\n' > src/preflight/tools/.gitignore
git -C src/preflight add tools/.gitignore
git -C src/preflight commit -q -m 'ignore generated tools cache'
target=$(git -C src/preflight rev-parse HEAD)
git -C src/preflight switch -q --detach "$old"
mkdir -p src/preflight/tools/cache
touch src/preflight/tools/cache/download.zip
rrpk_debian_excludes src/preflight
rrpk_source_preflight src/preflight "$target"
[[ -f src/preflight/tools/cache/download.zip ]]
[[ -z $(git -C src/preflight status --porcelain) ]]
if command -v file >/dev/null 2>&1; then
    cp "$BASH" src/preflight/new-tool
    rrpk_source_preflight src/preflight "$target"
    [[ -z $(git -C src/preflight status --porcelain) ]]
    [[ -f src/preflight/new-tool ]]
fi
touch src/preflight/real-source.c
reject rrpk_source_preflight src/preflight "$target"
[[ -f src/preflight/real-source.c ]]
rm src/preflight/real-source.c
git -C src/preflight add -f tools/cache/download.zip
reject rrpk_source_preflight src/preflight "$target"
git -C src/preflight reset -q HEAD -- tools/cache/download.zip
echo "PASS: dev, branch/tag/collection switching, preflight and build invalidation"
