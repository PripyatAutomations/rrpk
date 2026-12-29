#!/usr/bin/env bash
# Compatibility entry point for rrpk source reference handling.
# Callers source this file from the rrpk root after loading .modules and
# .package-scope.sh. Do not execute directly or source files from $PWD
# supplied by an untrusted caller.
_rrpk_source_refs_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd) || return
. "$_rrpk_source_refs_root/scripts/source-collection-defs.sh"
. "$_rrpk_source_refs_root/scripts/source-git-safety.sh"
. "$_rrpk_source_refs_root/scripts/source-sync.sh"
unset _rrpk_source_refs_root
