#!/usr/bin/env bash
# Usage: ./setup.sh [aurora|portable] [dry]
#
#   portable  User-level configs only: tmux, git, nvim, Nerd Font.
#             Needs no root and no particular distro.
#   aurora    Everything in portable, plus KDE, Firefox, CLI tools from
#             Homebrew and dev toolchains in distroboxes. Layers nothing onto
#             the image: what must live on the host belongs in the custom
#             image's Containerfile (see README).
#
#   dry       Print each command instead of running it.
#
# Before changing anything, each run archives the home folder to
# ~/setup-backups/<timestamp>/ (see backup below).
#
# Settings are added to the system, never swapped for it: KDE and git
# settings are merged key by key into the existing files. Whole files are
# copied only where this repo owns them (nvim, tmux, Konsole profile, ...).
cd "$(dirname "$0")" || exit 1

mode=$1
dry=$2
[ -z "$mode" ] && read -rp "Setup [aurora/portable] [dry]: " mode dry
DRY=
[ "$dry" = dry ] && DRY=1

run() {
    if [ -n "$DRY" ]; then echo "    $*"; else "$@"; fi
}

# Homebrew tools for the host. Candidates for baking into the custom image.
BREW_PKGS=(neovim ripgrep fd gh tmux lua-language-server texlab)

# Distroboxes: Fedora packages, and binaries to export to ~/.local/bin.
FEDORA_IMAGE="registry.fedoraproject.org/fedora-toolbox:$(rpm -E %fedora 2>/dev/null || echo latest)"
LATEX_PKGS=(texlive-scheme-medium latexmk zathura zathura-pdf-mupdf)
LATEX_BINS=(latexmk zathura)
CDEV_PKGS=(gcc gcc-c++ gdb make clang-tools-extra)
CDEV_BINS=(gcc g++ gdb make clangd)

WALLPAPERS=~/.local/share/wallpapers

# Every run archives the home folder here before changing anything.
BACKUPS=~/setup-backups

# ---- backup -----------------------------------------------------------------

# Archive the home folder, and the /etc files this script edits, into
# $BACKUPS/<timestamp>/. Skips caches, the trash, earlier backups and podman's
# container storage (rebuildable, and unreadable to tar under rootless podman).
# Stops the setup if the archive cannot be written.
backup() {
    local dir rc
    dir=$BACKUPS/$(date +%Y%m%d-%H%M%S)
    echo "==> Archiving home folder to $dir"
    run mkdir -p "$dir"
    run tar -czf "$dir/home.tar.gz" -C "$HOME" \
        --exclude=./setup-backups --exclude=./.cache \
        --exclude=./.local/share/containers --exclude=./.local/share/Trash \
        --exclude='./.var/app/*/cache' --warning=no-file-ignored .
    rc=$?
    # tar exits 1 when a file changed while being read (Plasma writes its
    # config constantly): the archive is still usable. 2 is a real failure.
    if [ "$rc" -gt 1 ]; then
        echo "Backup failed (tar exit $rc). Nothing was changed."
        exit 1
    fi
    if [ "$mode" = aurora ] && [ -f /etc/plasmalogin.conf ]; then
        run sudo cp -a /etc/plasmalogin.conf "$dir/"
    fi
    echo "    Restore with: tar -xzf $dir/home.tar.gz -C ~"
}

# ---- portable ---------------------------------------------------------------

user_configs() {
    echo "==> Copying tmux, nvim, clang-format and scripts"
    run cp tmux/.tmux.conf ~/
    run mkdir -p ~/.config/nvim ~/.local/bin
    run cp -r nvim/. ~/.config/nvim/
    run cp clangd/.clang-format ~/
    run cp bin/* ~/.local/bin/

    echo "==> Merging git settings"
    local key val
    while IFS='=' read -r key val; do
        run git config --global "$key" "$val"
    done < <(git config --file git/.gitconfig --list)
}

nerd_font() {
    local dir=~/.local/share/fonts/JetBrainsMonoNerd
    if fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd"; then
        echo "==> JetBrainsMono Nerd Font already installed"
        return
    fi
    echo "==> Installing JetBrainsMono Nerd Font"
    run mkdir -p "$dir"
    run curl -L -o "$dir/JetBrainsMono.zip" https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
    run unzip -o -q "$dir/JetBrainsMono.zip" -d "$dir"
    run rm "$dir/JetBrainsMono.zip"
    run fc-cache -f
}

warn_missing() {
    local missing=()
    for c in "$@"; do command -v "$c" >/dev/null || missing+=("$c"); done
    [ ${#missing[@]} -gt 0 ] && echo "==> Not installed (use your package manager): ${missing[*]}"
}

# ---- KDE --------------------------------------------------------------------

# kmerge OVERLAY TARGET: write each key of an overlay ini file into TARGET.
# Group headers like [A][B] become nested groups. Values are unescaped the
# way KConfig stores them (\t is a tab) and $HOME is expanded.
kmerge() {
    local overlay=$1 target=$2 line key val g
    local -a groups=() args
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in
        '' | '#'*) ;;
        '['*']')
            line=${line#[}
            line=${line%]}
            IFS=$'\x1f' read -ra groups <<<"${line//][/$'\x1f'}"
            ;;
        *=*)
            key=${line%%=*}
            printf -v val '%b' "${line#*=}"
            val=${val//\$HOME/$HOME}
            args=()
            for g in "${groups[@]}"; do args+=(--group "$g"); done
            run kwriteconfig6 --file "$target" "${args[@]}" --key "$key" "$val"
            ;;
        esac
    done <"$overlay"
}

# Window rules only apply once listed in [General] Order: append ours.
kwin_rule_order() {
    local order id
    order=$(kreadconfig6 --file kwinrulesrc --group General --key Order)
    for id in $(grep -oE '^\[[^]]+\]$' kde/kwinrulesrc | tr -d '[]'); do
        case ",$order," in *",$id,"*) ;; *) order=${order:+$order,}$id ;; esac
    done
    run kwriteconfig6 --file kwinrulesrc --group General --key Order "$order"
}

kde_configs() {
    local f name

    # Aurora's own theme stays. Only the cursor changes: applying it this way
    # (rather than writing kcminputrc) also syncs it to GTK apps like Firefox.
    echo "==> White cursor"
    run plasma-apply-cursortheme Breeze_Light

    echo "==> Copying wallpapers and Konsole profile"
    run mkdir -p "$WALLPAPERS" ~/.local/share/konsole
    run cp Theme/* "$WALLPAPERS"/
    run cp konsole/* ~/.local/share/konsole/

    echo "==> Merging KDE settings"
    for f in kde/*rc; do
        name=$(basename "$f")
        case "$name" in
        konsolestaterc) kmerge "$f" ~/.local/state/"$name" ;;
        *) kmerge "$f" ~/.config/"$name" ;;
        esac
    done
    kwin_rule_order
    run gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure

    echo "==> Desktop: no panels, wallpaper, notifications widget"
    run gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
        --method org.kde.PlasmaShell.evaluateScript \
        "$(sed "s|@WALLPAPER@|$WALLPAPERS/minecraftdirtbackground.png|" kde/desktop.js)"

    echo "==> Workbench folder"
    run mkdir -p ~/Workbench
    run kwriteconfig6 --file ~/Workbench/.directory --group "Desktop Entry" --key Icon folder-script
    run xdg-user-dirs-update --set PROJECTS ~/Workbench
    workbench_place
}

# Add Workbench to Dolphin's Places, after the entries KDE creates.
workbench_place() {
    local places=~/.local/share/user-places.xbel
    if [ ! -f "$places" ]; then
        echo "    No Places file yet: open Dolphin once, then rerun"
    elif ! grep -q "\"file://$HOME/Workbench\"" "$places"; then
        run sed -i "s|</xbel>| <bookmark href=\"file://$HOME/Workbench\">\n  <title>Workbench</title>\n </bookmark>\n</xbel>|" "$places"
    fi
}

firefox_layout() {
    echo "==> Installing Firefox layout"
    local p found=
    # Flatpak Firefox (Aurora's default) first, then a native install.
    for p in ~/.var/app/org.mozilla.firefox/.mozilla/firefox/*/prefs.js \
        ~/.var/app/org.mozilla.firefox/config/mozilla/firefox/*/prefs.js \
        ~/.config/mozilla/firefox/*/prefs.js ~/.mozilla/firefox/*/prefs.js; do
        [ -f "$p" ] && run cp firefox/user.js "$(dirname "$p")/" && found=1
    done
    [ -z "$found" ] && echo "    No Firefox profile yet: launch Firefox once, then rerun"
}

login_wallpaper() {
    # /etc and /var are writable on an atomic system, so plasmalogin can be
    # configured here. SDDM's wallpaper lives in /usr: leave it to the image.
    if systemctl is-enabled plasmalogin >/dev/null 2>&1; then
        echo "==> Setting login screen wallpaper"
        run sudo install -Dm644 Theme/minecraftdirtbackground.png /var/lib/plasmalogin/wallpapers/minecraftdirtbackground.png
        run sudo kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image file:///var/lib/plasmalogin/wallpapers/minecraftdirtbackground.png
    else
        echo "==> Login screen is not plasmalogin: skipping its wallpaper (set it in the custom image)"
    fi
}

# ---- dev tools --------------------------------------------------------------

brew_tools() {
    local brew
    brew=$(command -v brew || echo /home/linuxbrew/.linuxbrew/bin/brew)
    if [ ! -x "$brew" ] && [ -z "$DRY" ]; then
        echo "==> Homebrew not found: skipping ${BREW_PKGS[*]}"
        return
    fi
    echo "==> Installing CLI tools with Homebrew"
    run "$brew" install "${BREW_PKGS[@]}"
}

# make_box NAME "PKGS..." "BINS..."
make_box() {
    local name=$1 pkgs=$2 bins=$3 b
    echo "==> Distrobox '$name': $pkgs"
    if ! distrobox list 2>/dev/null | grep -qw "$name"; then
        run distrobox create --yes --name "$name" --image "$FEDORA_IMAGE"
    fi
    # shellcheck disable=SC2086  # pkgs and bins are word lists
    run distrobox enter "$name" -- sudo dnf install -y $pkgs
    for b in $bins; do
        run distrobox enter "$name" -- distrobox-export --bin "/usr/bin/$b" --export-path "$HOME/.local/bin"
    done
}

# ---- main -------------------------------------------------------------------

case "$mode" in
portable)
    backup
    user_configs
    nerd_font
    warn_missing nvim tmux git rg fd curl unzip
    echo "==> Done. nvim needs Neovim 0.12 or newer."
    ;;
aurora)
    if [ ! -e /run/ostree-booted ]; then
        echo "This is not an atomic (ostree) system. Use: $0 portable"
        exit 1
    fi
    backup
    user_configs
    nerd_font
    kde_configs
    firefox_layout
    login_wallpaper
    brew_tools
    make_box latex "${LATEX_PKGS[*]}" "${LATEX_BINS[*]}"
    make_box cdev "${CDEV_PKGS[*]}" "${CDEV_BINS[*]}"

    echo "==> Enabling sshd"
    run sudo systemctl enable --now sshd

    echo "==> Done. Log out and back in so the shortcuts take effect."
    ;;
*)
    echo "usage: $0 [aurora|portable] [dry]"
    exit 1
    ;;
esac
