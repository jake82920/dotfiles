cd "$(dirname "$0")"

systemctl --user stop plasma-plasmashell

cp -r config/* ~/.config/
cp -r local/* ~/.local/
cp -r tmux/.tmux.conf ~/
cp git/.gitconfig ~/
cp -r nvim ~/.config/
cp -r Theme/ ~/Pictures/

for p in ~/.config/mozilla/firefox/*/prefs.js ~/.mozilla/firefox/*/prefs.js; do
    [ -f "$p" ] && cp firefox/user.js "$(dirname "$p")/"
done

act=$(grep -m1 -oE '^[0-9a-f-]{36}' ~/.config/kactivitymanagerdrc)
[ -n "$act" ] && sed -i "s/^activityId=.\+/activityId=$act/" ~/.config/plasma-org.kde.plasma.desktop-appletsrc

systemctl --user start plasma-plasmashell

sudo cp dnf/dnf.conf /etc/dnf/dnf.conf

sudo dnf install neovim clangd ripgrep fd-find gvfs tmux yakuake

sudo systemctl enable --now sshd

mkdir -p ~/.local/share/fonts/JetBrainsMonoNerd
cd ~/.local/share/fonts/JetBrainsMonoNerd
curl -LO https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
unzip JetBrainsMono.zip
rm JetBrainsMono.zip
fc-cache -fv
fc-list | grep -i "JetBrainsMono Nerd"
