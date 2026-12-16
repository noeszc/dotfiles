#!/bin/sh
# Install every pstack skill for Claude Code, user-wide.
set -u

lock="$HOME/.agents/.skill-lock.json"

# use fnm's node when this shell has not loaded it
if ! command -v npx >/dev/null 2>&1 && command -v fnm >/dev/null 2>&1; then
  eval "$(fnm env)"
fi

# node and jq come from install/setup.sh
if ! command -v npx >/dev/null 2>&1; then
  echo "Falta node: corre install/setup.sh" >&2
  exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "Falta jq: corre install/setup.sh" >&2
  exit 1
fi

# quoted so the shell hands '*' to skills, which reads it as all skills
npx -y skills add backnotprop/pstack -g -a claude-code -y --no-telemetry --skill '*' || {
  echo "npx skills add failed" >&2
  exit 1
}

# every pstack skill in the lock must be in ~/.claude/skills
if [ ! -f "$lock" ]; then
  echo "No skill lock at $lock" >&2
  exit 1
fi
skills=$(jq -r '.skills | to_entries[] | select(.value.source == "backnotprop/pstack") | .key' "$lock") || {
  echo "Could not read $lock" >&2
  exit 1
}
if [ -z "$skills" ]; then
  echo "No pstack skills in $lock" >&2
  exit 1
fi
missing=""
for skill in $skills; do
  [ -f "$HOME/.claude/skills/$skill/SKILL.md" ] || missing="$missing $skill"
done
if [ -n "$missing" ]; then
  echo "Missing pstack skills:$missing" >&2
  exit 1
fi
set -- $skills
echo "pstack: all $# skills are in ~/.claude/skills"
