#!/usr/bin/env bash
# Audit and (optionally) remove redundant remote branches in RustyRig repos.
# Requires: gh (authenticated), git (>=2.38 for merge-tree --write-tree).
# No PRs, repositories, main/master, default branches, backups or release refs
# are ever deleted by this script.
set -euo pipefail

REPOS=(PripyatAutomations/rustyrig-fw PripyatAutomations/librustyaxe \
       PripyatAutomations/librrprotocol PripyatAutomations/rustyrig-www)
APPLY=0 REVIEW=0 YES=0 LIMIT=5 DELAY=75
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/rustyrig-branch-prune"
REPORT="$(pwd)/rustyrig-branch-audit.tsv"
usage() {
  cat <<'EOF'
Usage: bash rrpk-prune-branches.sh [options]
  (no options)                  audit only; NEVER deletes
  --apply                       delete PROVEN-REDUNDANT branches only
  --apply --review              additionally offer divergent/patch-equivalent branches for
                                per-branch inspection and manual deletion
  --yes                         skip confirmation only for proven redundant
  --limit N                     maximum deletions this run (default 5)
  --delay SECONDS               pause between deletions (default 75)
  --repo OWNER/REPO             restrict to one repository (repeatable)
  --cache-dir PATH              reuse fetched Git objects between batches
  --report PATH                 output audit TSV (default ./rustyrig-branch-audit.tsv)
  -h, --help                    show help

Requires Git 2.38+ for 'git merge-tree --write-tree'.
After each --apply run, rerun to resume. Remote branches are freshly fetched.
A divergent branch is NEVER deleted automatically, even with --yes.
EOF
}
CUSTOM=()
while (($#)); do
  case "$1" in
    --apply) APPLY=1;;
    --review) REVIEW=1;;
    --yes) YES=1;;
    --limit|--delay|--repo|--cache-dir|--report)
      opt=$1; shift; (($#)) || { echo "Missing value for $opt" >&2; exit 2; }
      case "$opt" in
        --limit) LIMIT=$1;; --delay) DELAY=$1;; --repo) CUSTOM+=("$1");;
        --cache-dir) CACHE=$1;; --report) REPORT=$1;;
      esac;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown argument: $1" >&2; usage >&2; exit 2;;
  esac
  shift
done
[[ $LIMIT =~ ^[0-9]+$ && $DELAY =~ ^[0-9]+$ ]] || {
  echo 'Limit and delay must be nonnegative integer values' >&2; exit 2;
}
(( LIMIT > 0 )) || { echo 'Limit must be at least 1' >&2; exit 2; }
if ((${#CUSTOM[@]})); then REPOS=("${CUSTOM[@]}"); fi
for repo in "${REPOS[@]}"; do
  case "$repo" in
    PripyatAutomations/rustyrig-fw|PripyatAutomations/librustyaxe|\
    PripyatAutomations/librrprotocol|PripyatAutomations/rustyrig-www) ;;
    *) echo "Refusing unexpected repository: $repo" >&2; exit 2;;
  esac
done
for exe in gh git; do command -v "$exe" >/dev/null || {
  echo "Please install $exe" >&2; exit 1;
}; done
# Confirm support without making any network calls.
grep -q -- '--write-tree' <<< "$(git merge-tree -h 2>&1 || true)" || {
  echo 'git merge-tree --write-tree is required (Git >= 2.38)' >&2; exit 1;
}
gh auth status >/dev/null 2>&1 || { echo 'Run gh auth login first' >&2; exit 1; }
mkdir -p -- "$CACHE" "$(dirname -- "$REPORT")"
printf 'repository\tbranch\tahead\tbehind\taction\n' > "$REPORT"
printf '%-39s %-60s %6s %6s %s\n' REPOSITORY BRANCH AHEAD BEHIND ACTION

# Treat backup and release refs as immutable, not merely non-default.
protected() {
  local b=$1 default=$2
  [[ $b == "$default" || $b == main || $b == master ||
     $b == backup/* || $b == backups/* || $b == release/* ||
     $b == releases/* || $b == hotfix/* ||
     $b =~ ^v[0-9]+([.][0-9]+)*([/-].*)?$ ]]
}
# Only branches already in main history or with an actual no-op virtual
# merge qualify for automatic deletion. Patch-ID matches are a review hint:
# changes could have subsequently been reverted on main.
classify() {
  local dir=$1 base=$2 branch=$3
  local b="refs/remotes/origin/$base" h="refs/remotes/origin/$branch"
  AHEAD=$(git -C "$dir" rev-list --count "$b..$h")
  BEHIND=$(git -C "$dir" rev-list --count "$h..$b")
  DECISION=REVIEW
  if (( AHEAD == 0 )); then DECISION=PROVEN-REDUNDANT; return; fi
  # A virtual merge yielding EXACTLY main's tree proves that the branch
  # introduces no content changes, regardless of SHA/rebase/squash history.
  local merged main_tree
  main_tree=$(git -C "$dir" rev-parse "$b^{tree}")
  merged=$(git -C "$dir" merge-tree --write-tree "$b" "$h" 2>/dev/null) || merged=''
  if [[ $merged == "$main_tree" ]]; then DECISION=PROVEN-REDUNDANT; return; fi
  # git cherry recognizes equivalent patch IDs with different commit SHAs,
  # but does NOT prove safe deletion (a change might have been reverted).
  # Mark for priority manual review, never automatic deletion.
  local lines count non_equiv
  lines=$(git -C "$dir" cherry "$b" "$h" 2>/dev/null) || return 0
  count=$(printf '%s\n' "$lines" | awk 'NF{n++}END{print n+0}')
  non_equiv=$(printf '%s\n' "$lines" | grep -cE '^\+ ' || true)
  if ((count == AHEAD && non_equiv == 0)); then DECISION=PATCH-EQUIVALENT-REVIEW; fi
}
remote_has_branch() {
  local dir=$1 branch=$2
  git -C "$dir" ls-remote --exit-code --heads origin "refs/heads/$branch" >/dev/null 2>&1
}
open_pr() {
  local repo=$1 branch=$2
  # One GitHub request per repo during audits, revalidated before deletion.
  if [[ ${PR_CACHE_REPO:-} == "$repo" ]]; then
    grep -Fxq -- "$branch" <<< "$PR_CACHE"
  else
    gh pr list -R "$repo" --state open --limit 1000 --json headRefName \
      --jq '.[].headRefName' | grep -Fxq -- "$branch"
  fi
}
# Avoid overwriting anything during an unexpected race.
refresh_and_recheck() {
  local repo=$1 dir=$2 base=$3 branch=$4 expected=$5
  local latest
  latest=$(gh api "repos/$repo" --jq '.default_branch') || return 1
  [[ $latest == "$base" ]] || { echo 'Default branch changed: aborting' >&2; return 1; }
  remote_has_branch "$dir" "$branch" || return 1
  git -C "$dir" fetch -q --no-tags origin \
    "+refs/heads/$base:refs/remotes/origin/$base" \
    "+refs/heads/$branch:refs/remotes/origin/$branch" || return 1
  local current
  current=$(git -C "$dir" rev-parse "refs/remotes/origin/$branch")
  [[ $current == "$expected" ]] || { echo "Branch changed during audit: $branch" >&2; return 1; }
  local current_prs
  current_prs=$(gh pr list -R "$repo" --state open --limit 1000 \
    --json headRefName --jq '.[].headRefName') || return 1
  if grep -Fxq -- "$branch" <<< "$current_prs"; then
    echo "Open PR appeared: $branch" >&2; return 1
  fi
  classify "$dir" "$base" "$branch"
}

deleted=0; proven=0; review=0; protected_n=0; failed=0
for repo in "${REPOS[@]}"; do
  name=${repo#*/}; dir="$CACHE/$name"
  printf "\nFetching %s (incremental Git object cache: %s)...\n" "$repo" "$dir" >&2
  if [[ ! -d $dir/.git ]]; then
    # Partial clone fetches commit/tree metadata, not every large source file.
    gh repo clone "$repo" "$dir" -- --quiet --filter=blob:none --no-checkout || {
      echo "Could not clone $repo" >&2; ((failed+=1)); continue;
    }
  fi
  git -C "$dir" fetch -q --no-tags --prune origin \
    '+refs/heads/*:refs/remotes/origin/*' || {
      echo "Could not update $repo" >&2; ((failed+=1)); continue;
    }
  base=$(gh api "repos/$repo" --jq '.default_branch') || {
    ((failed+=1)); continue;
  }
  [[ -n $base ]] || { ((failed+=1)); continue; }
  PR_CACHE=$(gh pr list -R "$repo" --state open --limit 1000 \
    --json headRefName --jq '.[].headRefName') || {
    echo "Could not verify open PRs for $repo" >&2
    ((failed+=1)); continue
  }
  PR_CACHE_REPO=$repo
  # Sort by commits ahead descending: large/divergent branches are audited
  # first. No branch list is hardcoded or limited to the old pasted report.
  entries=$(git -C "$dir" for-each-ref --format='%(refname:strip=3)' \
    refs/remotes/origin | grep -vxF HEAD || true)
  while IFS= read -r branch; do
    [[ -n $branch ]] || continue
    [[ $branch == "$base" ]] && continue
    if protected "$branch" "$base"; then
      echo -e "$repo\t$branch\t-\t-\tPROTECTED" >> "$REPORT"
      printf '%-39s %-60s %6s %6s %s\n' "$repo" "$branch" - - PROTECTED
      ((protected_n+=1)); continue
    fi
    classify "$dir" "$base" "$branch"
    if open_pr "$repo" "$branch"; then DECISION=OPEN-PR; fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$repo" "$branch" "$AHEAD" "$BEHIND" "$DECISION" >> "$REPORT"
    printf '%-39s %-60s %6s %6s %s\n' "$repo" "$branch" "$AHEAD" "$BEHIND" "$DECISION"
    case $DECISION in
      PROVEN-REDUNDANT) ((proven+=1));;
      REVIEW|PATCH-EQUIVALENT-REVIEW) ((review+=1));;
    esac
    ((APPLY)) || continue
    ((deleted < LIMIT)) || continue
    case $DECISION in
      PROVEN-REDUNDANT)
        if ((!YES)); then
          read -r -p "Delete verified redundant $repo:$branch? [y/N] " answer
          [[ $answer == [yY] || $answer == [yY][eE][sS] ]] || continue
        fi;;
      REVIEW|PATCH-EQUIVALENT-REVIEW)
        ((REVIEW)) || continue
        echo "--- Changes unique to $branch (against merge base) ---"
        git -C "$dir" log --format='%h %s' "origin/$base..origin/$branch" | head -n 12 || true
        git -C "$dir" diff --stat "origin/$base...origin/$branch" | tail -n 22 || true
        echo "WARNING: this branch is NOT proven redundant. Review it manually."
        read -r -p "Type 'delete $branch' to discard its UNIQUE commits: " answer
        [[ $answer == "delete $branch" ]] || continue;;
      *) continue;;
    esac
    expected=$(git -C "$dir" rev-parse "refs/remotes/origin/$branch")
    if ! refresh_and_recheck "$repo" "$dir" "$base" "$branch" "$expected"; then
      echo "Skipping: branch or GitHub state changed" >&2; continue
    fi
    if [[ $DECISION != PROVEN-REDUNDANT ]]; then
      ((REVIEW)) || continue
      # Even a manual deletion needs another explicit per-branch approval.
      read -r -p "Rechecked: still divergent. Type 'DELETE' to proceed: " answer
      [[ $answer == DELETE ]] || continue
    fi
    echo "Deleting $repo:$branch..."
    if gh api -X DELETE "repos/$repo/git/refs/heads/$branch" --silent; then
      ((deleted+=1))
      echo "DELETED $repo:$branch"
      if ((deleted >= LIMIT)); then
        echo "Batch limit of $LIMIT reached. Rerun for next batch."
        break 2
      fi
      sleep "$DELAY"
    else
      echo "Deletion failed/rate limited; stopping immediately." >&2
      exit 1
    fi
  done < <(printf '%s\n' "$entries" | while IFS= read -r b; do
    [[ -n $b && $b != HEAD ]] || continue
    n=$(git -C "$dir" rev-list --count "origin/$base..origin/$b" 2>/dev/null || echo 0)
    printf '%08d\t%s\n' "$n" "$b"
  done | sort -rn | cut -f2-)
done
printf '\nSummary: %d proven redundant, %d divergent requiring review, %d protected, %d deleted, %d errors\n' \
  "$proven" "$review" "$protected_n" "$deleted" "$failed"
echo "Audit report: $REPORT"
((failed==0))
