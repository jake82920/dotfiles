# dotfiles

```sh
./setup.sh portable [dry]   # any distro: tmux, git, nvim, Nerd Font
./setup.sh aurora [dry]     # Aurora (atomic KDE): everything
./check.sh [aurora|portable]
```

Each run first archives your home folder (minus caches and containers) to
`~/setup-backups/<timestamp>/home.tar.gz`, and stops if that fails. Restore
with `tar -xzf ~/setup-backups/<timestamp>/home.tar.gz -C ~`.

`dry` prints the commands instead of running them. `check.sh` only reads, and
exits with the number of failed checks.

## How files are applied

Settings are **added** to the system, never swapped in for it. Each file holds
only what differs from the defaults:

| Path | Holds | Applied by |
|---|---|---|
| `kde/*rc` | changed KDE keys only | merged key by key with `kwriteconfig6` |
| `kde/desktop.js` | desktop layout | Plasma scripting: removes panels, sets the wallpaper, adds the notifications widget |
| `git/.gitconfig` | git settings | merged with `git config --global` |
| `nvim/`, `tmux/`, `konsole/`, `clangd/`, `bin/` | files this repo owns | copied |
| `firefox/user.js` | toolbar layout, vertical tabs | copied into the profile, applied on every launch |
| `Theme/` | wallpapers | copied to `~/.local/share/wallpapers` |

`$HOME` in a `kde/` file is expanded on merge. The theme is Aurora's default
(Breeze Dark); only the cursor is changed, to white (Breeze_Light).

## portable

Copies the user-level configs and installs the font. It needs no root and
installs no packages: it lists any missing tools (nvim 0.12+, tmux, git,
ripgrep, fd) for the distro's package manager. The nvim config starts only
the language servers that are installed.

## aurora

Runs on an atomic (ostree) system and **layers nothing** onto the image:

| What | Where |
|---|---|
| neovim, ripgrep, fd, gh, tmux, lua-language-server, texlab | Homebrew |
| LaTeX (texlive, latexmk, zathura) | distrobox `latex`, exported to `~/.local/bin` |
| C toolchain (gcc, g++, gdb, make, clangd) | distrobox `cdev`, exported to `~/.local/bin` |
| codecs, Flathub, NVIDIA driver | already in Aurora (use the `-nvidia` image) |

The package lists are at the top of `setup.sh`. There is no panel: KRunner is
on Meta and Alt+Space, Overview on Meta+W, Konsole on F12.

## Toward a custom image

Things that belong in a Containerfile rather than here:

- **neovim** (and any other `BREW_PKGS` that should be in the base)
- **SDDM login wallpaper**: it lives under read-only `/usr`, so `setup.sh`
  only sets it for plasmalogin
