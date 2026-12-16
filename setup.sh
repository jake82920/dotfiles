#!/usr/bin/env bash
cd "$(dirname "$0")" || exit 1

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
run mkdir -p ~/.bashrc.d
run cp bash/editor.sh ~/.bashrc.d/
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

# KWin rereads kwinrc and the window rules now. Shortcuts load at the next
# login: the shortcut daemon runs inside KWin and keeps the old ones in memory
# until then, so log out right after this script, before changing any settings.
echo "==> Reloading KWin settings"
run gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure

echo "==> Setting login screen wallpaper"
run sudo install -Dm644 Theme/minecraftdirtbackground.png /var/lib/plasmalogin/wallpapers/minecraftdirtbackground.png
run sudo kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image file:///var/lib/plasmalogin/wallpapers/minecraftdirtbackground.png

echo "==> Setting git identity"
run git config --global user.name jake82920
run git config --global user.email 137302030+jake82920@users.noreply.github.com
run git config --global core.editor nvim

echo "==> Enabling sshd"
run sudo systemctl enable --now sshd

if fc-list | grep -qi "JetBrainsMono Nerd"; then
    echo "==> JetBrainsMono Nerd Font already installed"
else
    echo "==> Installing JetBrainsMono Nerd Font"
    font=~/.local/share/fonts/JetBrainsMonoNerd
    run mkdir -p "$font"
    run curl -fL -o "$font/JetBrainsMono.zip" https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
    run unzip -o -q "$font/JetBrainsMono.zip" -d "$font"
    run rm "$font/JetBrainsMono.zip"
    run fc-cache -f
fi

echo "==> Done. Log out now and back in to finish (shortcuts apply at login)."
