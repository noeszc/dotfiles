#!/bin/sh
# Prepare a PR for review: worktree, deps and context files.
set -eu

usage() { echo "usage: pr-review.sh <number> | pr-review.sh --clean <number>" >&2; exit 1; }
[ $# -ge 1 ] || usage

git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "run it inside a git repo" >&2; exit 1; }
main="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
name="$(basename "$main")"

# remove the review worktree and its branch
if [ "$1" = "--clean" ]; then
  [ $# -eq 2 ] || usage
  git -C "$main" worktree remove --force "$main.wt/review-$2"
  git -C "$main" branch -D "review-$2"
  exit 0
fi

num="$1"
tree="$main.wt/review-$num"
ctx="${TMPDIR:-/tmp}"; ctx="${ctx%/}/pr-review/$name-$num"
command mkdir -p "$ctx"

# PR data from GitHub, no model tokens
gh pr view "$num" --json number,title,body,author,url,baseRefName,headRefName,additions,deletions,changedFiles,files,commits,labels > "$ctx/pr.json"
gh pr diff "$num" > "$ctx/diff.patch"
jq -r '.files[].path' "$ctx/pr.json" > "$ctx/files.txt"
jq -r '.title + "\n" + .body' "$ctx/pr.json" | grep -oE '[A-Z][A-Z0-9]+-[0-9]+' | sort -u > "$ctx/tickets.txt" || true
gh pr view "$num" --comments > "$ctx/discussion.txt" || true
gh api "repos/{owner}/{repo}/pulls/$num/comments" --jq '.[] | "\(.path):\(.line // .original_line) \(.user.login): \(.body)"' > "$ctx/review-comments.txt" || true

# nearest REVIEW.md above the repo holds project lenses
command rm -f "$ctx/lenses.path"
dir="$main"
while [ "$dir" != "/" ]; do
  if [ -f "$dir/REVIEW.md" ]; then echo "$dir/REVIEW.md" > "$ctx/lenses.path"; break; fi
  dir="$(dirname "$dir")"
done

# fresh worktree at the PR head
if [ -d "$tree" ]; then
  git -C "$main" worktree remove --force "$tree"
  git -C "$main" branch -D "review-$num" >/dev/null 2>&1 || true
fi
git -C "$main" fetch origin "+pull/$num/head:review-$num"
git -C "$main" worktree add "$tree" "review-$num" >/dev/null

# dependencies with the repo's own manager and node version
cd "$tree"
if command -v fnm >/dev/null 2>&1 && { [ -f .node-version ] || [ -f .nvmrc ]; }; then
  eval "$(fnm env)"
  fnm use --install-if-missing >/dev/null
fi
if [ -f pnpm-lock.yaml ]; then set -- pnpm install --frozen-lockfile
elif [ -f yarn.lock ]; then set -- yarn install --frozen-lockfile
elif [ -f package-lock.json ]; then set -- npm ci
else set -- true
fi
"$@" > "$ctx/install.log" 2>&1 || echo "dependency install failed, see $ctx/install.log" >&2

size="$(jq '.additions + .deletions' "$ctx/pr.json")"
echo "context: $ctx"
echo "worktree: $tree"
echo "changed lines: $size"
[ "$size" -le 1500 ] || echo "warning: large PR; ask which part to review" >&2
