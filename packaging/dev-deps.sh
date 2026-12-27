#!/usr/bin/env bash
set -euo pipefail
sudo apt install \
    clang clang-tools clang-tidy \
    clang-format cppcheck \
    bear valgrind afl++ \
    python3-venv
