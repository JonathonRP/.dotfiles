#!/usr/bin/env bash
set -euo pipefail

repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
config="$HOME/.config/nvim"
if [[ -n "${XDG_CONFIG_HOME:-}" && "$XDG_CONFIG_HOME" != "$HOME/.config" ]]; then
  echo 'This installer expects the standard ~/.config directory.' >&2
  exit 1
fi
command -v stow >/dev/null || { echo 'GNU Stow is required.' >&2; exit 1; }
command -v nvim >/dev/null || { echo 'Neovim is required.' >&2; exit 1; }
if [[ -e "$config/init.lua" || -e "$config/init.vim" || -L "$config/init.lua" || -L "$config/init.vim" ]]; then
  if ! grep -qsF 'LazyVim/LazyVim' "$config/lua/config/lazy.lua" "$config/init.lua"; then
    echo 'An existing Neovim config is not recognized as LazyVim; leaving it alone.' >&2
    exit 1
  fi
  bootstrap=false
else
  bootstrap=true
fi

# Check for collisions before creating any links. Never adopt or overwrite an existing file.
stow --simulate --no-folding --dir="$repo" --target="$HOME" nvim
if [[ "${1:-}" == --dry-run ]]; then
  printf 'Neovim Stow preflight passed (fresh LazyVim bootstrap: %s).\n' "$bootstrap"
  exit 0
fi
stow --no-folding --dir="$repo" --target="$HOME" nvim
if "$bootstrap"; then
  # noclobber also protects an init.lua created after the preflight.
  (set -o noclobber; cat "$repo/scripts/nvim-init.lua" > "$config/init.lua")
fi
echo 'Neovim editing settings linked; existing theme files were not changed.'
