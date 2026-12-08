#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
. tools/source-refs.sh
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

mkdir -p cross deb src
if [[ -n $RRPK_REF_MODE ]]; then
   rrpk_select_refs
   exit
fi

for i in $(rrpk_selected_sources); do
   if [[ -d "src/$i/.git" ]]; then
      echo "Already cloned: src/$i"
      continue
   fi
   if [[ -e "src/$i" ]]; then
      echo "Refusing to replace non-Git source directory: src/$i" >&2
      exit 1
   fi
   git clone --depth=1 "https://github.com/PripyatAutomations/$i" "src/$i"
done
