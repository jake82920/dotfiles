#!/usr/bin/env bash
cd "$(dirname "$0")"

DRY=
[ "$1" = dry ] && DRY=1

# In dry mode, print each command instead of running it.
run() {
    if [ -n "$DRY" ]; then echo "    $*"; else "$@"; fi
}

echo "==> Installing packages"
if [ -e /run/ostree-booted ]; then
    # Atomic system (Aurora, Kinoite): the OS image is read-only, so dnf can't install.
    # Command-line tools come from Homebrew instead.
    need=()
    command -v nvim >/dev/null || need+=(neovim)
    command -v rg   >/dev/null || need+=(ripgrep)
    command -v fd   >/dev/null || need+=(fd)
    command -v tmux >/dev/null || need+=(tmux)
    command -v gh   >/dev/null || need+=(gh)
    if [ ${#need[@]} -gt 0 ]; then
        if ! command -v brew >/dev/null; then
            echo "    Homebrew not found; install it, then run this again."
            exit 1
        fi
        run brew install "${need[@]}"
    fi
else
    run sudo dnf install neovim ripgrep fd-find tmux wl-clipboard gh
fi

echo "==> Stopping plasmashell"
run systemctl --user stop plasma-plasmashell

echo "==> Copying configs"
run cp -r config/* ~/.config/
run cp -r local/* ~/.local/
run cp tmux/.tmux.conf ~/
run cp -r nvim ~/.config/
run cp -r Theme/ ~/Pictures/
run mkdir -p ~/Workbench
# Workbench replaces the default Projects folder; rmdir only removes it if empty.
[ -d ~/Projects ] && run rmdir ~/Projects

echo "==> Installing Firefox layout"
for p in ~/.config/mozilla/firefox/*/prefs.js ~/.mozilla/firefox/*/prefs.js ~/.var/app/org.mozilla.firefox/{config/mozilla,.mozilla}/firefox/*/prefs.js; do
    [ -f "$p" ] || continue
    run cp firefox/user.js "$(dirname "$p")/"
    ff=1
done
# Firefox only creates its profile the first time it opens.
[ -z "$ff" ] && echo "    No Firefox profile yet. Open Firefox once, close it, then run this again."

echo "==> Matching desktop to this machine's activity"
act=$(grep -m1 -oE '^[0-9a-f-]{36}' ~/.config/kactivitymanagerdrc)
[ -n "$act" ] && run sed -i "s/^activityId=.\+/activityId=$act/" ~/.config/plasma-org.kde.plasma.desktop-appletsrc

echo "==> Fixing home paths"
run sed -i "s|/home/jake|$HOME|g" ~/.local/share/user-places.xbel ~/.config/plasma-org.kde.plasma.desktop-appletsrc ~/.config/kscreenlockerrc ~/.local/share/konsole/Linus.colorscheme

echo "==> Starting plasmashell"
run systemctl --user start plasma-plasmashell

echo "==> Setting login screen wallpaper"
run sudo install -Dm644 Theme/minecraftdirtbackground.png /var/lib/plasmalogin/wallpapers/minecraftdirtbackground.png
run sudo kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image file:///var/lib/plasmalogin/wallpapers/minecraftdirtbackground.png

echo "==> Setting git identity"
run git config --global user.name jake82920
run git config --global user.email 137302030+jake82920@users.noreply.github.com

echo "==> Enabling sshd"
run sudo systemctl enable --now sshd

echo "==> Installing JetBrainsMono Nerd Font"
run mkdir -p ~/.local/share/fonts/JetBrainsMonoNerd
run cd ~/.local/share/fonts/JetBrainsMonoNerd
run curl -fLO https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
run unzip -o JetBrainsMono.zip
run rm JetBrainsMono.zip
run fc-cache -f

echo "==> Done. Log out and back in to finish."
