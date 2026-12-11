cd "$(dirname "$0")"

mode=$1
dry=$2
[ -z "$mode" ] && read -rp "Setup [full/lite] [dry]: " mode dry
DRY=
[ "$dry" = dry ] && DRY=1

# In dry mode, print each command instead of running it.
run() {
    if [ -n "$DRY" ]; then echo "    $*"; else "$@"; fi
}

case "$mode" in
lite)
    echo "==> Copying tmux, git, and nvim-lite configs"
    run cp tmux/.tmux.conf ~/
    run cp git/.gitconfig ~/
    run mkdir -p ~/.config/nvim
    run cp -r nvim-lite/. ~/.config/nvim/
    ;;
full)
    echo "==> Stopping plasmashell"
    run systemctl --user stop plasma-plasmashell

    echo "==> Copying configs"
    run cp -r config/* ~/.config/
    run cp -r local/* ~/.local/
    run cp -r tmux/.tmux.conf ~/
    run cp git/.gitconfig ~/
    run cp -r nvim ~/.config/
    run cp -r Theme/ ~/Pictures/
    run mkdir -p ~/Workbench
    run kwriteconfig6 --file ~/Workbench/.directory --group "Desktop Entry" --key Icon utilities-terminal

    echo "==> Installing Firefox layout"
    for p in ~/.config/mozilla/firefox/*/prefs.js ~/.mozilla/firefox/*/prefs.js; do
        [ -f "$p" ] && run cp firefox/user.js "$(dirname "$p")/"
    done

    echo "==> Matching desktop to this machine's activity"
    act=$(grep -m1 -oE '^[0-9a-f-]{36}' ~/.config/kactivitymanagerdrc)
    [ -n "$act" ] && run sed -i "s/^activityId=.\+/activityId=$act/" ~/.config/plasma-org.kde.plasma.desktop-appletsrc

    echo "==> Fixing home paths"
    run sed -i "s|/home/jake|$HOME|g" ~/.local/share/user-places.xbel ~/.config/plasma-org.kde.plasma.desktop-appletsrc ~/.config/kscreenlockerrc ~/.local/share/konsole/Linus.colorscheme

    echo "==> Starting plasmashell"
    run systemctl --user start plasma-plasmashell

    echo "==> Installing dnf.conf"
    run sudo cp dnf/dnf.conf /etc/dnf/dnf.conf

    echo "==> Setting login screen wallpaper"
    run sudo install -Dm644 Theme/minecraftdirtbackground.png /var/lib/plasmalogin/wallpapers/minecraftdirtbackground.png
    run sudo kwriteconfig6 --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image file:///var/lib/plasmalogin/wallpapers/minecraftdirtbackground.png

    echo "==> Enabling RPM Fusion"
    run sudo dnf install \
        https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
        https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm

    echo "==> Installing multimedia codecs"
    run sudo dnf swap ffmpeg-free ffmpeg --allowerasing
    run sudo dnf update @multimedia --setopt=install_weak_deps=False --exclude=PackageKit-gstreamer-plugin

    echo "==> Installing packages"
    run sudo dnf install neovim clangd gcc gdb ripgrep fd-find gvfs tmux yakuake gh

    echo "==> Enabling Flathub"
    run flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

    echo "==> Enabling sshd"
    run sudo systemctl enable --now sshd

    echo "==> Installing JetBrainsMono Nerd Font"
    run mkdir -p ~/.local/share/fonts/JetBrainsMonoNerd
    run cd ~/.local/share/fonts/JetBrainsMonoNerd
    run curl -LO https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
    run unzip JetBrainsMono.zip
    run rm JetBrainsMono.zip
    run fc-cache -fv
    [ -z "$DRY" ] && fc-list | grep -i "JetBrainsMono Nerd"

    echo "==> Done. Log out and back in to finish."
    ;;
*)
    echo "usage: $0 [full|lite] [dry]"
    exit 1
    ;;
esac
