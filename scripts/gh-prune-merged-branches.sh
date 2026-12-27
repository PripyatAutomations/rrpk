#!/usr/bin/env bash
# List and optionally delete ONLY GitHub branches fully contained in default branch.
# By default: dry-run, RustyRig-related repos in PripyatAutomations.
set -euo pipefail

org=PripyatAutomations
delete=0
yes=0
all_org=0
include_backups=0
repo_filter=()
usage() {
  cat <<'HELP'
Usage: gh-prune-merged-branches.sh [--org ORG] [--repo OWNER/NAME]...
       [--all-org] [--include-backups] [--delete] [--yes]

Default is a DRY RUN of RustyRig-related repos only. Branches with any
commits not in the default branch are never deleted, even if a PR was merged.

--repo             Audit one or more specific repositories
--all-org          Include all repos in the organization
--include-backups  Also consider backup/* and archive/* branches
--delete           Delete proven ancestor/identical branches (asks confirmation)
--yes              Skip delete confirmation (only with --delete)

Requires: gh authenticated with appropriate permissions; jq; git not needed.
HELP
}
while (($#)); do
  case "$1" in
    --org) (($# >= 2)) || { usage >&2; exit 2; }; org=$2; shift 2 ;;
    --repo) (($# >= 2)) || { usage >&2; exit 2; }; repo_filter+=("$2"); shift 2 ;;
    --all-org) all_org=1; shift ;;
    --include-backups) include_backups=1; shift ;;
    --delete) delete=1; shift ;;
    --yes) yes=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
command -v gh >/dev/null || { echo 'gh is required' >&2; exit 1; }
command -v jq >/dev/null || { echo 'jq is required' >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo 'gh auth login first' >&2; exit 1; }

if ((delete)); then
  echo 'DELETE mode: only branches with ahead_by == 0 will be considered.' >&2
  if ((!yes)); then
    read -r -p 'Type DELETE-MERGED to allow deletion: ' confirmation
    [[ "$confirmation" == DELETE-MERGED ]] || { echo 'Cancelled.' >&2; exit 1; }
  fi
fi

if ((${#repo_filter[@]})); then
  repos=("${repo_filter[@]}")
else
  mapfile -t repos < <(gh repo list "$org" --limit 1000 \
    --json nameWithOwner,isArchived \
    --jq '.[] | select(.isArchived | not) | .nameWithOwner')
fi

if (( !all_org && ${#repo_filter[@]} == 0 )); then
  filtered=()
  for repo in "${repos[@]}"; do
    name=${repo##*/}
    case "$name" in
      rustyrig-*|librustyaxe|librrprotocol|rrpk|callsign-lookup)
        filtered+=("$repo") ;;
    esac
  done
  repos=("${filtered[@]}")
fi

if ((${#repos[@]} == 0)); then
  echo 'No repositories selected.' >&2
  exit 1
fi

# URL-encoding branch names prevents names with slashes from breaking refs.
encode() { jq -rn --arg value "$1" '$value|@uri'; }
count_safe=0
count_review=0
count_deleted=0
count_error=0
count_protected=0
printf '%-37s %-59s %9s %9s %-14s\n' REPOSITORY BRANCH AHEAD BEHIND ACTION
for repo in "${repos[@]}"; do
  base=$(gh repo view "$repo" --json defaultBranchRef --jq '.defaultBranchRef.name') || {
    echo "Could not read default branch: $repo" >&2; ((count_error+=1)); continue;
  }
  [[ -n "$base" ]] || { ((count_error+=1)); continue; }
  mapfile -t open_heads < <(gh pr list -R "$repo" --state open \
    --limit 1000 --json headRefName --jq '.[].headRefName')
  if ! branch_json=$(gh api --paginate \
    "repos/$repo/branches?per_page=100"); then
    echo "Failed to list branches for $repo" >&2
    ((count_error+=1)); continue
  fi
  if ! branch_names=$(jq -sr '[.[][] | .name] | .[]' <<<"$branch_json"); then
    echo "Invalid or empty branch listing for $repo" >&2
    ((count_error+=1)); continue
  fi
  mapfile -t branches <<<"$branch_names"
  for branch in "${branches[@]}"; do
    [[ "$branch" == "$base" || "$branch" == main || "$branch" == master ]] && continue
    if ((!include_backups)) && [[ "$branch" == backup/* || "$branch" == archive/* || "$branch" == release/* ]]; then
      printf '%-37s %-59s %9s %9s %-14s\n' "$repo" "$branch" - - PROTECTED
      ((count_protected+=1))
      continue
    fi
    open=0
    for h in "${open_heads[@]}"; do
      [[ "$h" == "$branch" ]] && { open=1; break; }
    done
    if ((open)); then
      printf '%-37s %-59s %9s %9s %-14s\n' "$repo" "$branch" - - OPEN-PR
      ((count_protected+=1))
      continue
    fi
    url="repos/$repo/compare/$(encode "$base")...$(encode "$branch")"
    if ! result=$(gh api "$url" --jq '[.ahead_by,.behind_by] | @tsv' 2>/dev/null); then
      printf '%-37s %-59s %9s %9s %-14s\n' "$repo" "$branch" - - ERROR
      ((count_error+=1)); continue
    fi
    read -r ahead behind <<<"$result"
    if [[ "$ahead" != 0 ]]; then
      printf '%-37s %-59s %9s %9s %-14s\n' "$repo" "$branch" "$ahead" "$behind" REVIEW
      ((count_review+=1)); continue
    fi
    if ((!delete)); then
      printf '%-37s %-59s %9s %9s %-14s\n' "$repo" "$branch" "$ahead" "$behind" SAFE-TO-DELETE
      ((count_safe+=1))
    else
      # Recheck just before deleting to avoid deleting a branch that gained commits.
      if [[ $(gh api "$url" --jq '.ahead_by' 2>/dev/null || echo '?') != 0 ]]; then
        printf '%-37s %-59s %9s %9s %-14s\n' "$repo" "$branch" - - CHANGED
        ((count_error+=1)); continue
      fi
      if gh api -X DELETE "repos/$repo/git/refs/heads/$(encode "$branch")" >/dev/null 2>&1; then
        printf '%-37s %-59s %9s %9s %-14s\n' "$repo" "$branch" 0 "$behind" DELETED
        ((count_deleted+=1))
      else
        printf '%-37s %-59s %9s %9s %-14s\n' "$repo" "$branch" 0 "$behind" DELETE-FAILED
        ((count_error+=1))
      fi
    fi
  done
done
printf '\nSummary: %d safe, %d deleted, %d need review, %d protected, %d errors\n' \
  "$count_safe" "$count_deleted" "$count_review" "$count_protected" "$count_error"
((count_error == 0))
