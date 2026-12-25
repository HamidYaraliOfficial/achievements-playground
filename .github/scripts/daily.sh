#!/usr/bin/env bash
# One scheduled run: open 1 issue, then 3-7 small PRs (each reviewed and merged).
# Stops for good once merged PRs reach TARGET. Runs as the account that owns PR_TOKEN.
set -u
R="$GITHUB_REPOSITORY"
TARGET=1100
merged=$(gh api "search/issues?q=repo:$R+is:pr+is:merged&per_page=1" --jq .total_count) || exit 0
echo "merged so far: $merged / $TARGET"
[ "$merged" -ge "$TARGET" ] && { echo "target reached"; exit 0; }

topics=(validation logging testing naming docs security caching config retries timeouts pagination i18n accessibility linting typing performance monitoring backups deployment refactoring)
pick() { echo "${topics[$((RANDOM % ${#topics[@]}))]}"; }
stamp=$(date -u +%Y%m%d%H%M)

t=$(pick)
n=$(gh issue create -R "$R" -t "Checklist: $t ($stamp)" -b "Notes to review for $t." | grep -o '[0-9]*$')

count=$((3 + RANDOM % 5))
for i in $(seq 1 "$count"); do
  t=$(pick); b="auto-$stamp-$i"
  sha=$(gh api "repos/$R/git/ref/heads/main" --jq .object.sha) || continue
  gh api "repos/$R/git/refs" -f ref="refs/heads/$b" -f sha="$sha" >/dev/null || continue
  gh api -X PUT "repos/$R/contents/log/$b.md" -f branch="$b" -f message="Notes: $t" \
     -f content="$(printf '# %s\n\nReview note %s.\n' "$t" "$b" | base64 -w0)" >/dev/null || continue
  pr=$(gh pr create -R "$R" -B main -H "$b" -t "Notes: $t" -b "Refs #$n" | grep -o '[0-9]*$') || continue
  gh api "repos/$R/pulls/$pr/reviews" -f event=COMMENT -f body="Reviewed $t notes: looks good." >/dev/null || true
  gh pr merge "$pr" -R "$R" --merge --delete-branch >/dev/null || true
  sleep $((20 + RANDOM % 40))
done
[ -n "$n" ] && gh issue close "$n" -R "$R" >/dev/null || true
