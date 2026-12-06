#!/usr/bin/env bash
# Format tracked, first-party C sources in every rrpk source checkout.
# The authoritative format profile and smoke test live in rustyrig-fw.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
usage() {
   printf 'Usage: ./toolkit.sh indent [--self-test | --file src/repo/path/to/file.c]\n'
}
target_file=''
case "${1:-}" in
   '') ;;
   --self-test) [[ $# == 1 ]] || { usage >&2; exit 2; } ;;
   --file)
      [[ $# == 2 && "$2" == src/* && "$2" != *../* ]] || { usage >&2; exit 2; }
      target_file=$2
      ;;
   *) usage >&2; exit 2 ;;
esac

format_root="$root/src/rustyrig-fw"
if [[ ! -f "$format_root/.indent.pro" ||
      ! -f "$format_root/.uncrustify.cfg" ||
      ! -f "$format_root/tools/indent.sh" ]]; then
   printf 'Missing rustyrig-fw formatter configuration: %s\n' "$format_root" >&2
   printf 'Run ./toolkit.sh fetch (or update) first.\n' >&2
   exit 1
fi
for command in git indent uncrustify timeout; do
   if ! command -v "$command" >/dev/null 2>&1; then
      printf 'Required command not found: %s\n' "$command" >&2
      exit 1
   fi
done

# Test the exact authoritative two-pass formatting configuration without
# editing source files. Fail before starting the tree-wide run.
bash "$format_root/tools/indent.sh" --self-test
if [[ "${1:-}" == --self-test ]]; then
   exit 0
fi
format_timeout=${FORMAT_TIMEOUT:-120}
if [[ ! "$format_timeout" =~ ^[1-9][0-9]*$ ]]; then
   printf 'FORMAT_TIMEOUT must be a positive integer (seconds)\n' >&2
   exit 2
fi
mapfile -t indent_options < "$format_root/.indent.pro"
workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

# Include rrpk itself and every Git checkout under src/. Descend into owned
# nested repositories (e.g. rustyrig-fw/librustyaxe) without visiting vendor
# or external trees. Git's own tracked-file list excludes untracked/generated.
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
         ext|vendor|third_party|third-party|build|debian|node_modules|snippets|www) continue ;;
      esac
      if [[ -e "$child/.git" ]]; then
         discover_repo "$child"
      fi
   done
}
discover_repo "$root"
for dir in "$root"/src/*; do
   [[ -d "$dir" && ! -L "$dir" ]] || continue
   discover_repo "$dir"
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
      indent_status=0
      timeout --signal=TERM --kill-after=5s "${format_timeout}s" \
         indent -npro "${indent_options[@]}" "$dir/$file" -o "$workdir/indent.c" \
         2>"$workdir/indent.err" || indent_status=$?
      if ((indent_status != 0)); then
         printf 'GNU indent failed: %s/%s (exit %d)\n' "$relative" "$file" "$indent_status" >&2
         cat "$workdir/indent.err" >&2
         exit 1
      fi
      if [[ -s "$workdir/indent.err" ]]; then
         printf 'GNU indent warned on %s/%s; using original source for Uncrustify:\n' "$relative" "$file" >&2
         cat "$workdir/indent.err" >&2
         cp "$dir/$file" "$workdir/indent.c"
      fi
      uncrustify_status=0
      timeout --signal=TERM --kill-after=5s "${format_timeout}s" \
         uncrustify -q -c "$format_root/.uncrustify.cfg" -l C \
         -f "$workdir/indent.c" -o "$workdir/formatted.c" \
         2>"$workdir/uncrustify.err" || uncrustify_status=$?
      if ((uncrustify_status != 0)); then
         printf 'Uncrustify failed: %s/%s (exit %d)\n' "$relative" "$file" "$uncrustify_status" >&2
         if ((uncrustify_status == 124 || uncrustify_status == 137)); then
            printf 'Timeout after %ss; retry with FORMAT_TIMEOUT=300 if needed.\n' "$format_timeout" >&2
         fi
         cat "$workdir/uncrustify.err" >&2
         exit 1
      fi
      if [[ -s "$workdir/uncrustify.err" ]]; then
         printf 'Uncrustify diagnostic on %s/%s (aborting):\n' "$relative" "$file" >&2
         cat "$workdir/uncrustify.err" >&2
         exit 1
      fi
      if ! cmp -s "$dir/$file" "$workdir/formatted.c"; then
         cat "$workdir/formatted.c" > "$dir/$file"
         changed=$((changed+1))
      fi
   done < <(git -C "$dir" ls-files -z -- '*.c' '*.h')
   printf '%s: %d C/header files processed\n' "$relative" "$count"
done
if [[ -n "$target_file" && "$total" == 0 ]]; then
   printf 'Requested tracked C/header file not found: %s\n' "$target_file" >&2
   exit 2
fi
printf '\nFormatting complete: %d files in %d repos (%d changed).\n' \
   "$total" "${#repos[@]}" "$changed"
