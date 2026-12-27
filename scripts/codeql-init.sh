#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
codeql database create security-db \
    --language=c-cpp \
    --command="make -B -j4"

codeql database analyze security-db \
    codeql/cpp-queries \
    --format=sarif-latest \
    --output=security.sarif
