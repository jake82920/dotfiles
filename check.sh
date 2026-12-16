#!/usr/bin/env bash
cd "$(dirname "$0")"

# Read-only: verifies that setup.sh took effect.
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
check "Aurora theme (no Breeze Dark override)" '! grep -q "^LookAndFeelPackage=org.kde.breezedark" ~/.config/kdeglobals'
check "three virtual desktops"      '[ "$(kreadconfig6 --file kwinrc --group Desktops --key Number)" = 3 ]'
check "Konsole window rule active"  'kreadconfig6 --file kwinrulesrc --group General --key Order | grep -q 0cfb511f-485c-4364-b744-d5488ba808b5'
if [ -e /run/ostree-booted ]; then
    check "Aurora window rules kept" 'kreadconfig6 --file kwinrulesrc --group General --key Order | grep -q steam-flathub-fix'
fi
check "KRunner on Meta"             'kreadconfig6 --file kglobalshortcutsrc --group services --group org.kde.krunner.desktop --key _launch | grep -q "^Meta"'
check "Meta+H tiles left"           'kreadconfig6 --file kglobalshortcutsrc --group kwin --key "Window Quick Tile Left" | grep -q "^Meta+H"'
check "KRunner: docked at top"      'grep -q "^FreeFloating=false" ~/.config/krunnerrc'
check "login wallpaper"             'grep -q minecraft /etc/plasmalogin.conf'
check "sshd enabled"                'systemctl is-enabled sshd'
check "Nerd Font"                   'fc-list | grep -qi "JetBrainsMono Nerd"'

echo "==> Files"
check "Workbench folder"            '[ -d ~/Workbench ]'
check "Workbench sidebar icon"      'grep -A4 "Workbench" ~/.local/share/user-places.xbel | grep -q "folder-script"'
check "no Projects folder"           '[ ! -d ~/Projects ]'
check "Workbench in Places"         'grep -q "Workbench" ~/.local/share/user-places.xbel'
check "Workbench is XDG Projects"   'grep -q "XDG_PROJECTS_DIR=\"\$HOME/Workbench\"" ~/.config/user-dirs.dirs'
check "Firefox user.js"             'ls ~/.mozilla/firefox/*/user.js ~/.config/mozilla/firefox/*/user.js ~/.var/app/org.mozilla.firefox/{config/mozilla,.mozilla}/firefox/*/user.js 2>/dev/null | grep -q .'
check "git identity"                '[ "$(git config --global user.email)" = 137302030+jake82920@users.noreply.github.com ]'
check "tmux.conf"                   '[ -f ~/.tmux.conf ]'
check "nvim config"                 '[ -f ~/.config/nvim/init.lua ]'

echo "==> Packages"
for c in nvim rg fd tmux wl-copy gh; do
    check "$c installed" "command -v $c"
done

echo
[ "$fails" -eq 0 ] && echo "All checks passed." || echo "$fails check(s) failed."
exit "$fails"
