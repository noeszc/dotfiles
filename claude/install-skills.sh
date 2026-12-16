#!/bin/sh
# Install the pstack skills for Claude Code, user-wide.
set -u

skills="how why blast-radius architect figure-it-out interrogate swarm statechart tdd correct reflect ketchup unslop technical-writing sharpen arena bro"

# use fnm's node when this shell has not loaded it
if ! command -v npx >/dev/null 2>&1 && command -v fnm >/dev/null 2>&1; then
  eval "$(fnm env)"
fi
if ! command -v npx >/dev/null 2>&1; then
  echo "Falta node: corre install/setup.sh" >&2
  exit 1
fi

# one --skill per name; running it again installs the same set
args=""
for skill in $skills; do
  args="$args --skill $skill"
done
# shellcheck disable=SC2086
npx -y skills add backnotprop/pstack -g -a claude-code -y --no-telemetry $args || {
  echo "npx skills add failed" >&2
  exit 1
}

# every skill must be in ~/.claude/skills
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
