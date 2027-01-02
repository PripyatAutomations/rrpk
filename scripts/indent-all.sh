#!/usr/bin/env bash
# Format tracked, first-party C sources in every rrpk source checkout.
# Use the maintained client formatter, never the historical monorepo.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
usage() {
   printf 'Usage: ./toolkit indent [--self-test | --check] [--file src/repo/path/to/file.c]\n'
}
target_file=''
mode=--write
while (($#)); do
   case "$1" in
      --self-test|--check)
         [[ "$mode" == --write ]] || { usage >&2; exit 2; }
         mode=$1
         shift ;;
      --file)
         [[ $# -ge 2 && "$2" == src/* && "$2" != *../* ]] || { usage >&2; exit 2; }
         target_file=$2
         shift 2 ;;
      *) usage >&2; exit 2 ;;
   esac
done
[[ "$mode" != --self-test || -z "$target_file" ]] || { usage >&2; exit 2; }

# Never use a leftover historical checkout, even on direct or no-update builds.
if [[ -e src/rustyrig-fw || -L src/rustyrig-fw ]]; then
    . scripts/source-git-safety.sh
    rrpk_quarantine_retired_source || exit $?
fi
format_root="$root/src/rustyrig-client"
if [[ ! -f "$format_root/.clang-format" ||
      ! -f "$format_root/tools/indent.sh" ]]; then
   printf 'Missing rustyrig-client formatter configuration: %s\n' "$format_root" >&2
   printf 'Run ./toolkit fetch (or update) first.\n' >&2
   exit 1
fi
for command in git clang-format cc; do
   if ! command -v "$command" >/dev/null 2>&1; then
      printf 'Required command not found: %s\n' "$command" >&2
      exit 1
   fi
done

# Preflight C syntax and one-line control formatting before any tree edits.
bash "$format_root/tools/indent.sh" --self-test
if [[ "$mode" == --self-test ]]; then
   exit 0
fi
formatter=${CLANG_FORMAT:-clang-format}
style="file:$format_root/.clang-format"
workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

# Include rrpk and only configured first-party source repositories.
# Git's tracked-file list excludes untracked/generated files.
declare -A seen=()
repos=()
discover_repo() {
   local dir=$1 top
   [[ -d "$dir" && ! -L "$dir" ]] || return 0
   top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
   [[ "$top" == "$(cd "$dir" && pwd -P)" ]] || return 0
   [[ ! -v seen["$top"] ]] || return 0
   seen["$top"]=1
   repos+=("$top")
   local child
   for child in "$top"/*; do
      [[ -d "$child" && ! -L "$child" ]] || continue
      case "${child##*/}" in
         rustyrig-fw|.rrpk-retired|ext|vendor|third_party|third-party|build|debian|node_modules|snippets|www) continue ;;
      esac
      if [[ -e "$child/.git" ]]; then
         discover_repo "$child"
      fi
   done
}
discover_repo "$root"
. "$root/.modules"
for module in $SOURCES $TESTDATA_BUILD; do
   [[ $module != rustyrig-fw ]] || continue
   discover_repo "$root/src/$module"
done

total=0
changed=0
for dir in "${repos[@]}"; do
   relative=${dir#"$root"/}
   [[ "$dir" != "$root" ]] || relative=rrpk
   printf '\n=== Formatting %s ===\n' "$relative"
   count=0
   while IFS= read -r -d '' file; do
      case "$file" in
         ext/*|*/ext/*|vendor/*|*/vendor/*|third_party/*|*/third_party/*|third-party/*|*/third-party/*|\
         build/*|*/build/*|debian/*|*/debian/*|www/*|*/www/*|snippets/*|*/snippets/*|\
         node_modules/*|*/node_modules/*) continue ;;
         wire-registry.h|*/wire-registry.h|inc/eeprom_layout.h|inc/eeprom_types.h) continue ;;
      esac
      [[ -f "$dir/$file" && ! -L "$dir/$file" ]] || continue
      if [[ -n "$target_file" && "$relative/$file" != "$target_file" ]]; then
         continue
      fi
      count=$((count+1))
      total=$((total+1))
      printf '[%s] %s\n' "$relative" "$file"
      # clang-format recognizes compound literals and preserves C syntax.
      if ! "$formatter" --style="$style" "$dir/$file" > "$workdir/formatted.c"; then
         printf 'clang-format failed on %s/%s\n' "$relative" "$file" >&2
         exit 1
      fi
      if ! cmp -s "$dir/$file" "$workdir/formatted.c"; then
         changed=$((changed+1))
         if [[ "$mode" == --check ]]; then
            printf 'Would format: %s/%s\n' "$relative" "$file"
         else
            cat "$workdir/formatted.c" > "$dir/$file"
         fi
      fi
   done < <(git -C "$dir" ls-files -z -- '*.c' '*.h')
   printf '%s: %d C/header files processed\n' "$relative" "$count"
done
if [[ -n "$target_file" && "$total" == 0 ]]; then
   printf 'Requested tracked C/header file not found: %s\n' "$target_file" >&2
   exit 2
fi
printf '\nFormatting complete: %d files in %d repos (%d %s).\n' \
   "$total" "${#repos[@]}" "$changed" "$([[ "$mode" == --check ]] && echo pending || echo changed)"
if [[ "$mode" == --check && "$changed" -gt 0 ]]; then
   exit 1
fi
