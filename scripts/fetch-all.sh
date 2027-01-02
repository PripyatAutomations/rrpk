#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules
. .package-scope.sh
. scripts/source-refs.sh
. packaging/report.sh
rrpk_report_begin "SOURCE FETCH"
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

rrpk_quarantine_retired_source || exit $?
mkdir -p cross deb src
if [[ -n $RRPK_REF_MODE ]]; then
   rrpk_select_refs
   exit
fi

for i in $(rrpk_selected_sources); do
   [[ $i != rustyrig-fw ]] || { rrpk_ref_error "rustyrig-fw is retired"; exit 1; }
   if [[ -d "src/$i/.git" ]]; then
      rrpk_debian_excludes "src/$i"
      rrpk_note ok CACHED "Already cloned: src/$i"
      continue
   fi
   if [[ -e "src/$i" ]]; then
      echo "Refusing to replace non-Git source directory: src/$i" >&2
      exit 1
   fi
   rrpk_note step FETCH "$i"
   git clone --depth=1 "https://github.com/PripyatAutomations/$i" "src/$i"
   rrpk_debian_excludes "src/$i"
done
