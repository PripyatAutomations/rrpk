#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")"
. .modules
. .package-scope.sh
rrpk_scope_parse "$@" || { status=$?; [[ $status == 10 ]] && exit 0; exit "$status"; }

# Source trees are shared prerequisites for either package family.
OLD_PWD=$(pwd)
MY_SUM=$(sha256sum $0)
git pull
NEW_SUM=$(sha256sum $0)

[[ "$MY_SUM" != "$NEW_SUM" && "${RESTARTED:-0}" != 1 ]] && export RESTARTED=1 && exec bash "$0" "$@"

mkdir -p cross deb src

for i in ${BUILD}; do
   cd src/$i
   git stash || echo "Ok" 
   git pull --ff-only
   cd ${OLD_PWD}
done
