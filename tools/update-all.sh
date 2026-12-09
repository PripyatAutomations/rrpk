#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
. tools/source-refs.sh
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
old_head=$(git rev-parse --verify HEAD)
git pull --ff-only
new_head=$(git rev-parse --verify HEAD)
if [[ "$old_head" != "$new_head" ]]; then
   warning='' reset=''
   if [[ -t 2 && ${TERM:-dumb} != dumb && -z ${NO_COLOR+x} ]]; then
      warning=
   exit 75
fi

mkdir -p cross deb src
if [[ -n $RRPK_REF_MODE ]]; then
   rrpk_select_refs
   exit
fi

for i in $(rrpk_selected_sources); do
   if [[ ! -d "src/$i/.git" ]]; then
      if [[ -e "src/$i" ]]; then
         echo "Refusing to replace non-Git source directory: src/$i" >&2
         exit 1
      fi
      git clone --depth=1 "https://github.com/PripyatAutomations/$i" "src/$i"
   fi
   cd "src/$i"
   # An initialized but commit-free repository (e.g. rustyrig-testdata)
   # has no remote HEAD yet; git pull fails before its first commit.
   if git rev-parse --verify HEAD >/dev/null 2>&1; then
      if git symbolic-ref --quiet HEAD >/dev/null; then
         git stash || echo "Ok"
         git pull --ff-only
      else
         echo "Pinned detached checkout: $i $(git rev-parse --short HEAD); leaving unchanged"
      fi
   else
      echo "No commits yet in $i; preserving empty checkout"
   fi
   cd "$OLD_PWD"
done
\033[1;33m'
      reset=
   exit 75
fi

mkdir -p cross deb src
if [[ -n $RRPK_REF_MODE ]]; then
   rrpk_select_refs
   exit
fi

for i in $(rrpk_selected_sources); do
   if [[ ! -d "src/$i/.git" ]]; then
      if [[ -e "src/$i" ]]; then
         echo "Refusing to replace non-Git source directory: src/$i" >&2
         exit 1
      fi
      git clone --depth=1 "https://github.com/PripyatAutomations/$i" "src/$i"
   fi
   cd "src/$i"
   # An initialized but commit-free repository (e.g. rustyrig-testdata)
   # has no remote HEAD yet; git pull fails before its first commit.
   if git rev-parse --verify HEAD >/dev/null 2>&1; then
      if git symbolic-ref --quiet HEAD >/dev/null; then
         git stash || echo "Ok"
         git pull --ff-only
      else
         echo "Pinned detached checkout: $i $(git rev-parse --short HEAD); leaving unchanged"
      fi
   else
      echo "No commits yet in $i; preserving empty checkout"
   fi
   cd "$OLD_PWD"
done
\033[0m'
   fi
   {
      printf '\n%s%s%s\n' "$warning" '============================================================' "$reset"
      printf '%s  !!! BUILD STOPPED - RESTART REQUIRED !!!%s\n' "$warning" "$reset"
      printf '%s%s%s\n\n' "$warning" '============================================================' "$reset"
      printf '    rrpk itself was updated:\n'
      printf '      Old: %s\n      New: %s\n\n' "$old_head" "$new_head"
      printf '%s    ACTION REQUIRED: Re-run the same install/build command.%s\n\n' "$warning" "$reset"
      printf '    This run will not build or install anything.\n'
      printf '    Restarting ensures that all scripts use the new revision.\n\n'
      printf '%s%s%s\n\n' "$warning" '============================================================' "$reset"
   } >&2
   exit 75
fi

mkdir -p cross deb src
if [[ -n $RRPK_REF_MODE ]]; then
   rrpk_select_refs
   exit
fi

for i in $(rrpk_selected_sources); do
   if [[ ! -d "src/$i/.git" ]]; then
      if [[ -e "src/$i" ]]; then
         echo "Refusing to replace non-Git source directory: src/$i" >&2
         exit 1
      fi
      git clone --depth=1 "https://github.com/PripyatAutomations/$i" "src/$i"
   fi
   cd "src/$i"
   # An initialized but commit-free repository (e.g. rustyrig-testdata)
   # has no remote HEAD yet; git pull fails before its first commit.
   if git rev-parse --verify HEAD >/dev/null 2>&1; then
      if git symbolic-ref --quiet HEAD >/dev/null; then
         git stash || echo "Ok"
         git pull --ff-only
      else
         echo "Pinned detached checkout: $i $(git rev-parse --short HEAD); leaving unchanged"
      fi
   else
      echo "No commits yet in $i; preserving empty checkout"
   fi
   cd "$OLD_PWD"
done
