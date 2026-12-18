#!/bin/sh
# Prepare a PR for review: worktree, deps and context files.
set -eu
usage() { echo "usage: pr-review.sh <number> [path ...] | --clean <number> | --post <number> | --submit <number> approve|comment|changes" >&2; exit 1; }
[ $# -ge 1 ] || usage
git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "run it inside a git repo" >&2; exit 1; }
main="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
name="$(basename "$main")"
ctxdir() { d="${TMPDIR:-/tmp}"; echo "${d%/}/pr-review/$name-$1"; }
# post the draft as a pending review only the user sees
if [ "$1" = "--post" ]; then
  [ $# -eq 2 ] || usage
  ctx="$(ctxdir "$2")"
  [ -f "$ctx/review.json" ] || { echo "no review.json in $ctx" >&2; exit 1; }
  head="$(git -C "$main" rev-parse --verify -q "refs/pr-review/$2")" || { echo "run the review first" >&2; exit 1; }
  jq --arg sha "$head" '{commit_id: $sha, body: .body, comments: [.comments[] | {path, line, side: "RIGHT", body}]}' "$ctx/review.json" > "$ctx/payload.json"
  if ! gh api --method POST "repos/{owner}/{repo}/pulls/$2/reviews" --input "$ctx/payload.json" --jq .html_url; then
    echo "inline comments rejected; moving them to the body" >&2
    jq --arg sha "$head" '{commit_id: $sha, body: (.body + "\n\n" + ([.comments[] | "`\(.path):\(.line)` \(.body)"] | join("\n\n")))}' "$ctx/review.json" > "$ctx/payload.json"
    gh api --method POST "repos/{owner}/{repo}/pulls/$2/reviews" --input "$ctx/payload.json" --jq .html_url
  fi
  exit 0
fi
# submit the pending review with the event the user chose
if [ "$1" = "--submit" ]; then
  [ $# -eq 3 ] || usage
  case "$3" in approve) ev=APPROVE ;; comment) ev=COMMENT ;; changes) ev=REQUEST_CHANGES ;; *) usage ;; esac
  id="$(gh api "repos/{owner}/{repo}/pulls/$2/reviews" --jq '[.[] | select(.state == "PENDING")][0].id')"
  [ -n "$id" ] && [ "$id" != "null" ] || { echo "no pending review on #$2" >&2; exit 1; }
  # keep edits made on GitHub while pending
  body="$(gh api "repos/{owner}/{repo}/pulls/$2/reviews/$id" --jq .body)"
  gh api --method POST "repos/{owner}/{repo}/pulls/$2/reviews/$id/events" -f event="$ev" -f body="$body" --jq .html_url
  exit 0
fi
# remove the review worktree and its ref
if [ "$1" = "--clean" ]; then
  [ $# -eq 2 ] || usage
  git -C "$main" worktree remove --force "$main.wt/review-$2"
  git -C "$main" update-ref -d "refs/pr-review/$2" || true
  git -C "$main" branch -D "review-$2" >/dev/null 2>&1 || true
  exit 0
fi
num="$1"; shift
[ $# -gt 0 ] || set -- .
tree="$main.wt/review-$num"
ctx="$(ctxdir "$num")"
command mkdir -p "$ctx"
# PR data from GitHub, no model tokens
gh pr view "$num" --json number,title,body,author,url,baseRefName,headRefName,additions,deletions,changedFiles,files,commits,labels > "$ctx/pr.json"
jq -r '.title + "\n" + .body' "$ctx/pr.json" | grep -oE '[A-Z][A-Z0-9]+-[0-9]+' | sort -u > "$ctx/tickets.txt" || true
gh pr view "$num" --comments > "$ctx/discussion.txt" || true
gh api "repos/{owner}/{repo}/pulls/$num/comments" --jq '.[] | "\(.path):\(.line // .original_line) \(.user.login): \(.body)"' > "$ctx/review-comments.txt" || true
# CI status, read later against the diff
gh pr checks "$num" > "$ctx/checks.txt" 2>&1 || true
# nearest REVIEW.md above the repo holds project lenses
command rm -f "$ctx/lenses.path"
dir="$main"
while [ "$dir" != "/" ]; do
  if [ -f "$dir/REVIEW.md" ]; then echo "$dir/REVIEW.md" > "$ctx/lenses.path"; break; fi
  dir="$(dirname "$dir")"
done
# worktree at the PR head, reused if unchanged
base="$(jq -r .baseRefName "$ctx/pr.json")"
git -C "$main" fetch origin "+pull/$num/head:refs/pr-review/$num" "+refs/heads/$base:refs/remotes/origin/$base"
head="$(git -C "$main" rev-parse "refs/pr-review/$num")"
fresh=1
if [ -d "$tree" ]; then
  if [ "$(git -C "$tree" rev-parse HEAD)" = "$head" ]; then fresh=0
  else git -C "$main" worktree remove --force "$tree"
  fi
fi
[ "$fresh" -eq 0 ] || git -C "$main" worktree add --detach "$tree" "$head" >/dev/null
cd "$tree"
# diff of the chosen paths, no lockfiles or snapshots
set -- "$@" ':(exclude,glob)**/pnpm-lock.yaml' ':(exclude,glob)**/yarn.lock' ':(exclude,glob)**/package-lock.json' ':(exclude,glob)**/*.snap'
git diff --merge-base "origin/$base" HEAD -- "$@" > "$ctx/diff.patch"
git diff --merge-base "origin/$base" HEAD --name-only -- "$@" > "$ctx/files.txt"
git diff --merge-base "origin/$base" HEAD --numstat -- "$@" \
  | awk -F'\t' '{ n = split($3, p, "/"); m = n - 1 < 4 ? n - 1 : 4; k = m < 1 ? "." : p[1]; for (i = 2; i <= m; i++) k = k "/" p[i]; s[k] += $1 + $2 } END { for (k in s) print s[k] "\t" k }' \
  | sort -rn > "$ctx/areas.txt"
# dependencies only for a new worktree
install() {
  if command -v fnm >/dev/null 2>&1 && { [ -f .node-version ] || [ -f .nvmrc ]; }; then
    eval "$(fnm env)"
    fnm use --install-if-missing >/dev/null
  fi
  if [ -f pnpm-lock.yaml ]; then pnpm install --frozen-lockfile
  elif [ -f yarn.lock ]; then yarn install --frozen-lockfile
  elif [ -f package-lock.json ]; then npm ci
  fi
}
if [ "$fresh" -eq 1 ]; then
  install > "$ctx/install.log" 2>&1 || echo "dependency install failed, see $ctx/install.log" >&2
fi
size="$(awk -F'\t' '{ s += $1 } END { print s + 0 }' "$ctx/areas.txt")"
echo "context: $ctx"
echo "worktree: $tree"
echo "changed lines: $size"
[ "$size" -le 1500 ] || echo "warning: large PR; pick paths from $ctx/areas.txt and run again with them" >&2
