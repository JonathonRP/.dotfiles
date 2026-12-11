## For use with vs code devcontainers

## Installation

- Ubuntu/devcontainer: `./install.sh`
- Arch Linux or Omarchy: `./install-omarchy.sh`

The Arch/Omarchy installer uses `omarchy pkg add` when Omarchy is available,
otherwise it uses `sudo pacman`. It links the `vim`, `lazygit`, `gitcz`, `fish`,
`nu`, and `nvim` Stow packages, then installs `git-cz` into `~/.local/bin`.

### Neovim only

Run `./install-omarchy.sh --nvim-only --dry-run` to check for conflicts, then
`./install-omarchy.sh --nvim-only` to link the Neovim package. This requires
Stow, Git, and Neovim but doesn't install system packages or need sudo.

The package adds Vim shortcuts and editing defaults, Neo-tree, surround, and
Fugitive to LazyVim. If no Neovim config exists, it writes a minimal LazyVim
bootstrap. It won't replace an existing non-LazyVim config or theme files.
OmniSharp is enabled if the existing user-space installation or executable
is available; the installer does not install a .NET SDK or language server.
