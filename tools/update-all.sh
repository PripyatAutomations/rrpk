#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

# Maintainer development is on main. A clean master checkout can still
# report "Already up to date" while missing every main-only toolkit change.
# Never switch branches or merge divergent histories implicitly.
branch=$(git branch --show-current)
if [[ "$branch" != main ]]; then
   printf 'rrpk update requires the main branch (currently: %s).\\n' "${branch:-detached HEAD}" >&2
   printf 'Your current checkout has not been changed.\\n' >&2
   printf 'Switch explicitly with:\\n' >&2
   printf '  git fetch origin main\\n' >&2
   printf '  git switch main  # or: git switch -c main --track origin/main\\n' >&2
   printf '  ./toolkit.sh update\\n' >&2
   exit 2
fi

# Source trees are shared prerequisites for either package family.
OLD_PWD=$(pwd)
MY_SUM=$(sha256sum $0)
git pull
NEW_SUM=$(sha256sum $0)

[[ "$MY_SUM" != "$NEW_SUM" && "${RESTARTED:-0}" != 1 ]] && export RESTARTED=1 && exec bash "$0" "$@"

mkdir -p cross deb src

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
      git stash || echo "Ok"
      git pull --ff-only
   else
      echo "No commits yet in $i; preserving empty checkout"
   fi
   cd "$OLD_PWD"
done
