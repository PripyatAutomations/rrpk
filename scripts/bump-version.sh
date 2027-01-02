#!/usr/bin/env bash
# Bump and publish version-only commits from the rrpk source bundle.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

usage() {
   cat <<'HELP'
Usage: ./toolkit bump [--patch|--minor|--major] [--dry-run] [--no-release]

Bump version/packaging metadata in core and optional first-party src/ repositories, then:
  * commit ONLY version files, never unrelated working-tree changes;
  * push the release commit to origin/main without force;
  * create a GitHub Release (vX.Y.Z) targeting that exact commit with gh;
  * mark each bumped checkout for a full rebuild on its NEXT build.
    No build or installation is performed by bump itself.
    Versions ending in -rcN are prereleases.

  --patch       Increment patch version (default)
  --minor       Increment minor and reset patch
  --major       Increment major and reset minor/patch
  --dry-run     Preflight/preview only; no version edits, push or release
  --no-release  Push version commits but skip creating GitHub releases

Requires authenticated gh for releases: gh auth login
Run ./toolkit push separately to commit unrelated source edits.
Partially completed multi-repository releases are NOT rolled back.
HELP
}

args=()
mode_seen=false
dry_run=false
release=true
while (($#)); do
   case "$1" in
      --patch|--minor|--major)
         if $mode_seen; then echo 'Only one bump mode may be used' >&2; exit 2; fi
         args+=("$1"); mode_seen=true; shift ;;
      --dry-run) dry_run=true; shift ;;
      --no-release) release=false; shift ;;
      -h|--help) usage; exit 0 ;;
      *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
   esac
done

source ./.modules
source ./packaging/rebuild-state.sh
allowed=(librustyaxe librustyrig-patchbay librrprotocol callsign-lookup librustyrig rustyrig-rrserver rustyrig-client rustyrig-rrbridge rustyrig-modems rustyrig-modems-gpl3)
modules=()
for module in $BUILD $OPTIONAL_BUILD; do
   valid=false
   for name in "${allowed[@]}"; do [[ $module != "$name" ]] || valid=true; done
   if ! $valid || [[ ! -f "src/$module/tools/bump-version.sh" ]]; then
      echo "Missing/unrecognized project or bump script: src/$module" >&2
      exit 1
   fi
   modules+=("$module")
done
(("${#modules[@]}")) || { echo 'No first-party modules configured' >&2; exit 1; }

command -v git >/dev/null || { echo 'git is required' >&2; exit 1; }
if $release; then
   command -v gh >/dev/null || {
      echo 'GitHub CLI (gh) is required for releases; install it or use --no-release' >&2
      exit 1
   }
   gh auth status >/dev/null || {
      echo 'gh is not authenticated; run gh auth login or use --no-release' >&2
      exit 1
   }
fi

# Only files that per-repository scripts/bump-version.sh can update.
version_paths() {
   local dir=$1 spec
   printf '%s\n' .version debian/changelog
   [[ ! -f "$dir/CHANGELOG" ]] || printf '%s\n' CHANGELOG
   [[ ! -f "$dir/PKGBUILD" ]] || printf '%s\n' PKGBUILD
   [[ ! -f "$dir/packaging/PKGBUILD" ]] || printf '%s\n' packaging/PKGBUILD
   for spec in "$dir"/packaging/*.spec; do
      [[ ! -f "$spec" ]] || printf '%s\n' "packaging/${spec##*/}"
   done
}

# Validate ALL modules before changing any files.
for module in "${modules[@]}"; do
   dir="$ROOT/src/$module"
   [[ -d "$dir/.git" ]] || { echo "Missing Git checkout: $dir" >&2; exit 1; }
   origin=$(git -C "$dir" remote get-url origin)
   case "$origin" in
      "https://github.com/PripyatAutomations/$module"|"https://github.com/PripyatAutomations/$module.git"|\
      "git@github.com:PripyatAutomations/$module"|"git@github.com:PripyatAutomations/$module.git"|\
      "ssh://git@github.com/PripyatAutomations/$module"|"ssh://git@github.com/PripyatAutomations/$module.git") ;;
      *) echo "Refusing unexpected origin for $module: $origin" >&2; exit 1 ;;
   esac
   branch=$(git -C "$dir" symbolic-ref --quiet --short HEAD) || {
      echo "Detached HEAD in $module; refusing release" >&2; exit 1
   }
   [[ $branch == main ]] || {
      echo "Refusing bump on $module branch '$branch' (expected main)" >&2; exit 1
   }
   if ! git -C "$dir" diff --cached --quiet; then
      echo "Staged changes in $module: commit or unstage before bump" >&2
      exit 1
   fi
   mapfile -t paths < <(version_paths "$dir")
   if [[ -n $(git -C "$dir" status --porcelain -- "${paths[@]}") ]]; then
      echo "Dirty version files in $module; refusing to overwrite them" >&2
      exit 1
   fi
   echo "=== Preflight: $module ==="
   (cd "$dir" && bash tools/bump-version.sh "${args[@]}" --dry-run)
   git -C "$dir" fetch --quiet origin main
   git -C "$dir" merge-base --is-ancestor refs/remotes/origin/main HEAD || {
      echo "Remote main has diverged in $module; pull --ff-only first" >&2
      exit 1
   }
   version=$(tr -d '[:space:]' < "$dir/.version")
   [[ $version =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)(-rc[0-9]+)?$ ]] || {
      echo "Invalid .version in $module" >&2; exit 1
   }
   major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]} patch=${BASH_REMATCH[3]}
   case ${args[0]:---patch} in
      --major) next="$((10#$major + 1)).0.0" ;;
      --minor) next="$((10#$major)).$((10#$minor + 1)).0" ;;
      *) next="$((10#$major)).$((10#$minor)).$((10#$patch + 1))" ;;
   esac
   tag="v$next"
   if ! remote_tag=$(git -C "$dir" ls-remote --tags origin "refs/tags/$tag" "refs/tags/$tag^{}"); then
      echo "Unable to query remote tags in $module" >&2; exit 1
   fi
   [[ -z $remote_tag ]] || {
      echo "Remote tag already exists: $module $tag" >&2; exit 1
   }
   if $release && gh release view "$tag" --repo "PripyatAutomations/$module" >/dev/null 2>&1; then
      echo "GitHub release already exists: $module $tag" >&2; exit 1
   fi
   echo "Checked $module/main -> $tag"
done

if $dry_run; then
   echo 'Dry run complete: no version files changed, commits pushed or releases created.'
   exit 0
fi

for module in "${modules[@]}"; do
   dir="$ROOT/src/$module"
   echo "=== Bump and publish: $module ==="
   (cd "$dir" && bash tools/bump-version.sh "${args[@]}")
   # Persistent local marker is written before publishing: even if a later
   # push/release fails, the next build will not reuse old-version objects.
   rrpk_rebuild_mark_pending "$module"
   version=$(tr -d '[:space:]' < "$dir/.version")
   tag="v$version"
   mapfile -t paths < <(version_paths "$dir")
   git -C "$dir" add -- "${paths[@]}"
   if git -C "$dir" diff --cached --quiet; then
      echo "No changed version files to commit in $module" >&2; exit 1
   fi
   git -C "$dir" commit -m "release: $module $tag"
   sha=$(git -C "$dir" rev-parse --verify HEAD)
   git -C "$dir" push origin HEAD:refs/heads/main
   echo "$module: pushed $sha to main"
   if $release; then
      opts=(--repo "PripyatAutomations/$module" --target "$sha"
            --title "$module $tag" --generate-notes)
      [[ $version != *-rc* ]] || opts+=(--prerelease)
      gh release create "$tag" "${opts[@]}"
      echo "$module: published $tag at $sha"
   fi
done
echo 'Version bump and publication completed.'
