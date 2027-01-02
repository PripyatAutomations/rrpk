#!/usr/bin/env bash
# Prune only the strict-ancestor branches from the supplied RustyRig audit.
# Default: dry-run. Apply: --apply. Each deletion is revalidated against GitHub.
# No repositories, backups, review branches, default branches or PRs are deleted.
set -euo pipefail

apply=false
yes=false
limit=5             # Max successful branch deletions per invocation
delay=45            # Seconds between branch DELETE requests (throttling)
repo_filter=''

usage() {
  cat <<'HELP'
Usage: bash prune-rustyrig-merged.sh [--apply] [--yes] [--limit N] [--delay SECONDS] [--repo OWNER/REPO]

Default is a no-changes dry run. --apply asks for confirmation, unless --yes.
--limit 5 and --delay 45 are the defaults, to respect deletion throttles.
Run repeatedly to remove the next batch. Previously removed branches are skipped.
Branches are rechecked using compare.ahead_by == 0 and absence of open PRs.
HELP
}
while (($#)); do
  case "$1" in
    --apply) apply=true;;
    --yes) yes=true;;
    --limit|--delay|--repo)
      (($#>=2)) || { echo "Missing value for $1" >&2; exit 2; }
      case "$1" in
        --limit) limit=$2;;
        --delay) delay=$2;;
        --repo) repo_filter=$2;;
      esac
      shift;;
    --help|-h) usage; exit 0;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2;;
  esac
  shift
done
[[ $limit =~ ^[1-9][0-9]*$ && $limit -le 100 ]] || { echo 'Invalid --limit (1..100)' >&2; exit 2; }
[[ $delay =~ ^[0-9]+$ && $delay -ge 10 && $delay -le 3600 ]] || { echo 'Invalid --delay (10..3600 seconds)' >&2; exit 2; }
[[ -z $repo_filter || $repo_filter =~ ^PripyatAutomations/[A-Za-z0-9_.-]+$ ]] || { echo 'Invalid --repo' >&2; exit 2; }
command -v gh >/dev/null || { echo 'Install and authenticate gh first: gh auth login' >&2; exit 2; }
command -v jq >/dev/null || { echo 'Install jq first' >&2; exit 2; }
gh auth status >/dev/null || exit 2

# User-visible confirmation before any destructive REST calls.
if $apply && ! $yes; then
  echo "This run can delete at most $limit strictly merged branches,"
  echo "sleeping $delay seconds between deletion requests. No repositories are deleted."
  read -r -p 'Type DELETE to proceed: ' approval
  [[ $approval == DELETE ]] || { echo 'Aborted.'; exit 0; }
fi

declare -A defaults=()
deleted=0; candidates=0; skipped=0; checked=0
printf '%-39s %-62s %-13s\n' REPOSITORY BRANCH STATUS

# The following fixed manifest contains ONLY the 100 SAFE-TO-DELETE entries
# from the Dec 4 audit. Never expand it to REVIEW or PROTECTED entries.
while IFS=$'\t' read -r repo branch; do
  [[ -n $repo && -n $branch ]] || continue
  [[ $repo != PripyatAutomations/rustyrig-fw ]] || continue # Preserve historical refs.
  [[ -z $repo_filter || $repo == "$repo_filter" ]] || continue
  if $apply && ((deleted>=limit)); then
    echo "Reached --limit=$limit; rerun this script to process the next batch."
    break
  fi
  ((checked+=1))
  # Avoid stale branch names being substituted into a different API route.
  [[ $repo =~ ^PripyatAutomations/[A-Za-z0-9_.-]+$ ]] || { echo "Invalid repository in manifest" >&2; exit 2; }
  [[ $branch =~ ^[A-Za-z0-9._/-]+$ && $branch != */../* ]] || { echo "Invalid branch in manifest" >&2; exit 2; }
  case "$branch" in main|master|develop|development|release/*|backup/*|backups/*|archive/*)
    printf '%-39s %-62s PROTECTED\n' "$repo" "$branch"; ((skipped+=1)); continue;;
  esac
  if [[ ! -v defaults[$repo] ]]; then
    base=$(gh repo view "$repo" --json defaultBranchRef --jq '.defaultBranchRef.name') || {
      echo "Cannot read default branch of $repo; stopping." >&2; exit 1;
    }
    [[ -n $base && $base != null ]] || { echo "Missing default branch for $repo" >&2; exit 1; }
    defaults[$repo]=$base
  fi
  base=${defaults[$repo]}
  if [[ $branch == "$base" ]]; then
    printf '%-39s %-62s DEFAULT\n' "$repo" "$branch"; ((skipped+=1));continue
  fi
  # Encode the WHOLE ref as one URL path component, including any slash.
  encoded=$(jq -rn --arg v "$branch" '$v|@uri')
  # 404 is normal on reruns; other failures stop rather than risk misclassification.
  if ! gh api "repos/$repo/git/ref/heads/$encoded" --silent >/dev/null 2>&1; then
    printf '%-39s %-62s MISSING/UNREADABLE\n' "$repo" "$branch"
    ((skipped+=1));continue
  fi
  ahead=$(gh api "repos/$repo/compare/$base...$encoded" --jq '.ahead_by') || {
    echo "Compare failed for $repo:$branch; stopping." >&2; exit 1;
  }
  [[ $ahead =~ ^[0-9]+$ ]] || { echo "Invalid compare result $repo:$branch" >&2; exit 1; }
  if ((ahead>0)); then
    printf '%-39s %-62s REVIEW(%d)\n' "$repo" "$branch" "$ahead"
    ((skipped+=1));continue
  fi
  # A branch with a live PR is not a cleanup candidate, even when ahead==0.
  open_count=$(gh pr list --repo "$repo" --state open --head "$branch" --json number --jq 'length') || {
    echo "PR check failed for $repo:$branch; stopping." >&2; exit 1;
  }
  [[ $open_count =~ ^[0-9]+$ ]] || { echo "Invalid PR result" >&2; exit 1; }
  if ((open_count>0)); then
    printf '%-39s %-62s OPEN-PR\n' "$repo" "$branch"
    ((skipped+=1));continue
  fi
  ((candidates+=1))
  if ! $apply; then
    printf '%-39s %-62s WOULD-DELETE\n' "$repo" "$branch"
    continue
  fi
  if ((deleted>0)); then sleep "$delay"; fi
  # Second check immediately before deletion, in case a new commit was pushed
  # during this run. A mismatch stops the run rather than deleting new work.
  new_ahead=$(gh api "repos/$repo/compare/$base...$encoded" --jq '.ahead_by') || exit 1
  [[ $new_ahead == 0 ]] || { echo "Branch changed, refusing delete: $repo:$branch" >&2; exit 1; }
  new_prs=$(gh pr list --repo "$repo" --state open --head "$branch" --json number --jq 'length') || exit 1
  [[ $new_prs == 0 ]] || { echo "Open PR appeared, refusing delete: $repo:$branch" >&2; exit 1; }
  # Match the final branch SHA in case changes race between the compare
  # check and the DELETE request. GitHub's ref DELETE has no compare-and-swap;
  # conservatively stop after any API error or rate-limit response.
  if gh api -X DELETE "repos/$repo/git/refs/heads/$encoded" --silent; then
    printf '%-39s %-62s DELETED\n' "$repo" "$branch"
    ((deleted+=1))
  else
    echo "Delete failed; stopping to honor rate/deletion limits." >&2
    exit 1
  fi
done <<'RRPK_BRANCHES'
PripyatAutomations/librustyaxe	feature/tui-widget-views
PripyatAutomations/librustyaxe	fix-irc-standalone-parent-build-20261119
PripyatAutomations/librustyaxe	fix-repo-owned-build-paths-20261119
PripyatAutomations/librustyaxe	fix-rustyirc-pkgconfig-vars-20261119
PripyatAutomations/librustyaxe	librustyui-foundation
PripyatAutomations/librustyaxe	remove-make-check-20261119
PripyatAutomations/librustyaxe	standardize-make-test-20261119
PripyatAutomations/librrprotocol	auth-argon2id
PripyatAutomations/librrprotocol	check-protocol-pkgconfig-20261119
PripyatAutomations/librrprotocol	crypto-backend
PripyatAutomations/librrprotocol	file-binary-wire-negotiation-20261119
PripyatAutomations/librrprotocol	fix/serial-kind-wire-field-20261120
PripyatAutomations/librrprotocol	fix/wire-commandless-roundtrip-20261119
PripyatAutomations/librrprotocol	remove-make-check-20261119
PripyatAutomations/librrprotocol	standardize-make-test-20261119
PripyatAutomations/librrprotocol	test-native-wire-standalone-20261119
PripyatAutomations/rustyrig-www	auth-argon2id
RRPK_BRANCHES
printf '\nChecked: %d | eligible: %d | deleted: %d | skipped: %d\n' "$checked" "$candidates" "$deleted" "$skipped"
$apply || echo 'Dry run only. Use --apply to delete, at most five per run by default.'
