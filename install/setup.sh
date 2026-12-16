#!/usr/bin/env bash
# One entry point for a new machine.
cd "$(dirname "$0")/.." || exit 1

# run one step; stop and name it if it fails
step () {
  local name=$1
  shift
  echo "==> $name"
  "$@" || { echo "setup.sh: stopped, $name failed" >&2; exit 1; }
}

step "git submodule init (tpm)" git submodule init
step "git submodule update (tpm)" git submodule update
step "install/homebrew.sh" bash install/homebrew.sh

# load brew into this bash
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
else
  echo "setup.sh: stopped, Homebrew did not get installed" >&2
  exit 1
fi

step "install/packages.sh" bash install/packages.sh
step "install/bootsrap.sh" bash install/bootsrap.sh
