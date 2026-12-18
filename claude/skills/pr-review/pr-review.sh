#!/bin/sh
# Prepare a PR for review: worktree, deps and context files.
set -eu
usage() { echo "usage: pr-review.sh <number> [path ...] | pr-review.sh --clean <number>" >&2; exit 1; }
[ $# -ge 1 ] || usage
git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "run it inside a git repo" >&2; exit 1; }
main="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
name="$(basename "$main")"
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
ctx="${TMPDIR:-/tmp}"; ctx="${ctx%/}/pr-review/$name-$num"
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
