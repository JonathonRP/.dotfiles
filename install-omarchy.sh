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

packages=(git stow fish nushell starship neovim lazygit nodejs npm curl ttf-meslo-nerd)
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
stow --restow --target="$HOME" vim lazygit gitcz fish nu starship
stow --no-folding --restow --target="$HOME" terminal-profiles omarchy
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
fi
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
fish -c "tide configure --auto --style=Rainbow --prompt_colors='True color' --show_time='24-hour format' --rainbow_prompt_separators=Slanted --powerline_prompt_heads=Sharp --powerline_prompt_tails=Round --powerline_prompt_style='Two lines, character' --prompt_connection=Disconnected --powerline_right_prompt_frame=No --prompt_spacing=Sparse --icons='Few icons' --transient=Yes"
fish -i -c 'tide reload' >/dev/null 2>&1 || true

# Configure Starship for Nushell and Bash (matching Fish Tide prompt).
if command -v starship >/dev/null 2>&1; then
  mkdir -p "$HOME/.local/share/nushell/vendor/autoload"
  starship init nu > "$HOME/.local/share/nushell/vendor/autoload/starship.nu"
  if [[ -f "$HOME/.bashrc" ]] && ! grep -qs 'starship init bash' "$HOME/.bashrc"; then
    cat >> "$HOME/.bashrc" <<'EOF'

# Tide-matching Starship prompt
export STARSHIP_CONFIG="$HOME/.config/starship.toml"
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
fi
EOF
  fi
fi

echo "Dotfiles linked and Arch/Omarchy packages installed."
echo "Start a new shell to load the updated configuration."
