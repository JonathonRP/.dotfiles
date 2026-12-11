#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" == --nvim-only ]]; then
  shift
  exec "$DOTFILES_DIR/scripts/install-nvim.sh" "$@"
fi

if [[ ! -r /etc/os-release ]]; then
  echo "Cannot identify this operating system (/etc/os-release is missing)." >&2
  exit 1
fi

# shellcheck disable=SC1091
source /etc/os-release
if [[ "${ID:-}" != "arch" && "${ID_LIKE:-}" != *arch* ]]; then
  echo "This installer supports Arch Linux and Omarchy only (detected: ${PRETTY_NAME:-unknown})." >&2
  exit 1
fi

packages=(git stow fish nushell neovim lazygit nodejs npm curl ttf-meslo-nerd)
if command -v omarchy >/dev/null 2>&1; then
  echo "Installing packages with Omarchy..."
  omarchy pkg add "${packages[@]}"
else
  if ! command -v pacman >/dev/null 2>&1; then
    echo "Neither Omarchy nor pacman was found; cannot install packages." >&2
    exit 1
  fi
  echo "Installing packages with pacman..."
  sudo pacman -S --needed "${packages[@]}"
fi

if ! command -v stow >/dev/null 2>&1; then
  echo "GNU Stow was not found after package installation." >&2
  exit 1
fi

cd "$DOTFILES_DIR"
echo "Linking dotfile packages..."
stow --restow --target="$HOME" vim lazygit gitcz fish nu
"$DOTFILES_DIR/scripts/install-nvim.sh"

if ! command -v npm >/dev/null 2>&1; then
  echo "npm was not found after package installation." >&2
  exit 1
fi

# Install globally for this user, without writing into system-owned Node directories.
echo "Installing git-cz into ~/.local/bin..."
npm install --global --prefix "$HOME/.local" git-cz

if ! command -v fish >/dev/null 2>&1; then
  echo "fish was not found after package installation." >&2
  exit 1
fi

# Install Fisher, then install/update plugins declared by fish_plugins.
if ! fish -c 'type -q fisher'; then
  echo "Installing Fisher..."
  fish -c 'curl --fail --silent --show-error --location https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher install jorgebucaran/fisher'
fi
fish -c 'fisher update </dev/null'

echo "Dotfiles linked and Arch/Omarchy packages installed."
echo "Start a new shell to load the updated configuration."
