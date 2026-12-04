#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")"
. .modules

mkdir -p cross deb src

for i in ${SOURCES:-$BUILD}; do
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
