cd "$(dirname "$0")"

# Read-only: verifies that setup.sh (and nvidia_setup.sh) took effect.
fails=0
check() {
    if eval "$2" >/dev/null 2>&1; then
        echo "  ok    $1"
    else
        echo "  FAIL  $1"
        fails=$((fails + 1))
    fi
}

echo "==> Repo"
check "no uncommitted changes"      'out=$(git status --porcelain) && [ -z "$out" ]'
check "nothing unpushed"            'out=$(git log --oneline origin/main..HEAD) && [ -z "$out" ]'

echo "==> Desktop"
act=$(grep -m1 -oE '^[0-9a-f-]{36}' ~/.config/kactivitymanagerdrc 2>/dev/null)
check "desktop matches activity"    '[ -n "$act" ] && grep -q "activityId=$act" ~/.config/plasma-org.kde.plasma.desktop-appletsrc'
check "no hardcoded /home/jake"     '! grep -q "/home/jake" ~/.config/plasma-org.kde.plasma.desktop-appletsrc ~/.local/share/user-places.xbel || [ "$HOME" = /home/jake ]'
check "Konsole: no title bar"       'grep -q "^decorationpolicyrule=2" ~/.config/kwinrulesrc'
check "Konsole: toolbars hidden"    'grep -q "^State=" ~/.local/state/konsolestaterc'
check "Konsole: profile"            'grep -q "DefaultProfile=LinuxTechTips.profile" ~/.config/konsolerc'
check "Yakuake autostart"           '[ -f ~/.config/autostart/yakuake.desktop ]'
check "login wallpaper"             'grep -q minecraft /etc/plasmalogin.conf'

echo "==> Files"
check "Workbench folder"            '[ -d ~/Workbench ]'
check "Workbench icon"              'grep -q "Icon=folder-script" ~/Workbench/.directory'
check "Workbench in Places"         'grep -q "Workbench" ~/.local/share/user-places.xbel'
check "Workbench is XDG Projects"   'grep -q "XDG_PROJECTS_DIR=\"\$HOME/Workbench\"" ~/.config/user-dirs.dirs'
check "Firefox user.js"             'ls ~/.mozilla/firefox/*/user.js || ls ~/.config/mozilla/firefox/*/user.js'
check "gitconfig"                   'grep -q noreply ~/.gitconfig'
check "tmux.conf"                   '[ -f ~/.tmux.conf ]'
check "nvim config"                 '[ -f ~/.config/nvim/init.lua ]'

echo "==> System"
check "dnf.conf"                    'grep -q "installonly_limit=2" /etc/dnf/dnf.conf'
check "RPM Fusion"                  'rpm -q rpmfusion-free-release rpmfusion-nonfree-release'
check "full ffmpeg (x264)"          'ffmpeg -hide_banner -encoders | grep -q libx264'
for c in nvim clangd gcc gdb rg fd tmux yakuake gh; do
    check "$c installed" "command -v $c"
done
check "Nerd Font"                   'fc-list | grep -qi "JetBrainsMono Nerd"'
check "Flathub"                     'flatpak remotes | grep -q flathub'
check "sshd enabled"                'systemctl is-enabled sshd'

if lspci 2>/dev/null | grep -qi nvidia; then
    echo "==> NVIDIA"
    check "driver loaded"           'nvidia-smi'
fi

echo "==> GitHub"
check "SSH auth"                    'ssh -T -o BatchMode=yes -o ConnectTimeout=5 git@github.com 2>&1 | grep -q "successfully authenticated"'

echo
[ "$fails" -eq 0 ] && echo "All checks passed." || echo "$fails check(s) failed."
exit "$fails"
