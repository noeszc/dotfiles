#!/usr/bin/env bash

DOTFILES="$(cd "$(dirname "$0")/.." && pwd -P)"

brew bundle --file "$DOTFILES/install/Brewfile" || { echo "brew bundle failed" >&2; exit 1; }

# node through fnm, only when no version is installed yet
eval "$(fnm env)" || { echo "fnm is not available" >&2; exit 1; }
if fnm list | grep -q ' v[0-9]'; then
  echo "fnm already has node versions; leaving them as they are"
else
  fnm install --lts --use && fnm default "$(fnm current)" || { echo "Could not install node with fnm" >&2; exit 1; }
fi
