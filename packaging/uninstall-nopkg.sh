#!/bin/bash
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."
. .modules

echo 'Uninstalling unpackaged RustyRig builds; packaged installations are unaffected.'

OLD_PWD=$(pwd)
for i in ${BUILD}; do
   cd src/$i
   make uninstall
   cd "${OLD_PWD}"
done
