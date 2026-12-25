#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
. scripts/source-refs.sh
. scripts/rrpk-update-impact.sh
. packaging/report.sh
rrpk_report_begin 'SOURCE UPDATE'
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

# rrpk development happens on master. Do not silently update a different
# local branch while reporting that everything is current.
branch=$(git branch --show-current)
if [[ "$branch" != master ]]; then
   printf 'rrpk update requires master (currently: %s).\n' "${branch:-detached HEAD}" >&2
   printf 'Switch with: git switch master\n' >&2
   exit 2
fi

# Source trees are shared prerequisites for either package family.
OLD_PWD=$(pwd)
# A caller may already have sourced rrpk's old scope/build definitions.
# Continuing inside that process after an rrpk upgrade mixes script versions.
RRPK_REPORT_STAGE='updating rrpk'
old_head=$(git rev-parse --verify HEAD)
rrpk_note step UPDATE "Checking rrpk/master"
git pull --ff-only
new_head=$(git rev-parse --verify HEAD)
if [[ "$old_head" != "$new_head" ]]; then
   if rrpk_update_requires_restart "$old_head" "$new_head"; then
      rrpk_banner restart "!!! BUILD STOPPED - RESTART REQUIRED !!!" \
         "rrpk build/toolkit files were updated:" "Old: $old_head" "New: $new_head" \
         "ACTION REQUIRED: Re-run the same install/build command." \
         "This run will not build or install anything."
      exit 75
   fi
   rrpk_note ok UPDATE "rrpk changed only in GitHub Actions workflows; continuing without a needless restart"
fi

RRPK_REPORT_STAGE="selecting source repositories"
mkdir -p cross deb src
if [[ -n $RRPK_REF_MODE ]]; then
   rrpk_select_refs
   exit
fi

for i in $(rrpk_selected_sources); do
   rrpk_note step UPDATE "$i"
   if [[ ! -d "src/$i/.git" ]]; then
      if [[ -e "src/$i" ]]; then
         echo "Refusing to replace non-Git source directory: src/$i" >&2
         exit 1
      fi
      git clone --depth=1 "https://github.com/PripyatAutomations/$i" "src/$i"
   fi
   rrpk_debian_excludes "src/$i"
   cd "src/$i"
   # An initialized but commit-free repository (e.g. rustyrig-testdata)
   # has no remote HEAD yet; git pull fails before its first commit.
   if git rev-parse --verify HEAD >/dev/null 2>&1; then
      if git symbolic-ref --quiet HEAD >/dev/null; then
         git fetch
         if ! target=$(git rev-parse --verify '@{upstream}^{commit}'); then
            echo "Cannot update src/$i: current branch has no upstream; select a source collection or set its tracking branch." >&2
            exit 1
         fi
         cd "$OLD_PWD"
         rrpk_source_preflight "src/$i" "$target"
         cd "src/$i"
         git merge --no-overwrite-ignore --ff-only "$target"
      else
         echo "Pinned detached checkout: $i $(git rev-parse --short HEAD); leaving unchanged"
      fi
   else
      echo "No commits yet in $i; preserving empty checkout"
   fi
   cd "$OLD_PWD"
   rrpk_debian_excludes "src/$i"
done
