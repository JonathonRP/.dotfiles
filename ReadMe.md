## For use with vs code devcontainers

## Installation

- Windows/PowerShell: `.\install.ps1`
- Ubuntu/devcontainer: `./install.sh`
- Arch Linux or Omarchy: `./install-omarchy.sh`

### Windows / PowerShell

Run `.\install.ps1` from PowerShell (supports both PowerShell 7 and Windows PowerShell 5.1).
It installs Oh My Posh, Starship, Neovim, lazygit, Nushell, `git-cz`, and PowerShell modules
(`Terminal-Icons`, `PSReadLine`, `z`), links or copies configs (PowerShell `user_profile.ps1`
and `fish-tide.omp.json`, `$PROFILE` loaders, `starship.toml`, `.czrc`, `lazygit`, `nushell`,
and the LazyVim Neovim add-on), installs Meslo Nerd Font per-user, and sets it as the default
font in Windows Terminal.

Useful flags:
- `.\install.ps1 -PowerShellOnly` — install only PowerShell prompt, profile, modules, and font
- `.\install.ps1 -Copy` — copy config files instead of symlinking
- `.\install.ps1 -IncludeWsl` — install WSL Arch Linux (`-WslDistro archlinux`, requires Admin) or run `./install-omarchy.sh` (or `./install.sh` for Ubuntu) inside WSL
- `.\install.ps1 -DryRun` — preview actions without making changes

### Arch / Omarchy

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
