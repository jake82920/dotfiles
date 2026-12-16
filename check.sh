#!/usr/bin/env bash
# Usage: ./check.sh [aurora|portable]
# Read-only: verifies that setup.sh took effect. Exits with the number of
# failed checks. With no mode, picks aurora on an atomic system.
cd "$(dirname "$0")" || exit 1

mode=$1
if [ -z "$mode" ]; then
    if [ -e /run/ostree-booted ]; then mode=aurora; else mode=portable; fi
fi
case "$mode" in aurora|portable) ;; *) echo "usage: $0 [aurora|portable]"; exit 1 ;; esac
echo "Checking: $mode"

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
check "nothing unpushed"            'out=$(git log --oneline @{upstream}..HEAD) && [ -z "$out" ]'

echo "==> User configs"
check "gitconfig"                   'grep -q noreply ~/.gitconfig'
check "tmux.conf"                   '[ -f ~/.tmux.conf ]'
check "nvim config"                 '[ -f ~/.config/nvim/init.lua ]'
check "clang-format"                '[ -f ~/.clang-format ]'
check "power script (tmux)"         '[ -x ~/.local/bin/power ]'
check "Nerd Font"                   'fc-list | grep -qi "JetBrainsMono Nerd"'
check "Neovim >= 0.12"              'nvim --headless "+lua os.exit(vim.fn.has(\"nvim-0.12\") == 1 and 0 or 1)"'
for c in tmux git rg fd; do
    check "$c installed" "command -v $c"
done

if [ "$mode" = aurora ]; then
    echo "==> System"
    check "atomic (ostree) system"  '[ -e /run/ostree-booted ]'
    check "no layered packages"     '! rpm-ostree status --booted | grep -q LayeredPackages'
    check "sshd enabled"            'systemctl is-enabled sshd'
    check "Flathub"                 'flatpak remotes | grep -q flathub'
    if lspci 2>/dev/null | grep -qi nvidia; then
        check "NVIDIA driver loaded" 'nvidia-smi'
    fi

    echo "==> Desktop"
    appletsrc=~/.config/plasma-org.kde.plasma.desktop-appletsrc
    check "Breeze Dark"                 '[ "$(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage)" = org.kde.breezedark.desktop ]'
    check "no panels"                   '! grep -qE "^formfactor=(2|3)$" "$appletsrc"'
    check "desktop wallpaper"           'grep -q "^Image=.*minecraftdirtbackground.png" "$appletsrc"'
    check "notifications widget"        'grep -q "^plugin=org.kde.plasma.notifications$" "$appletsrc"'
    check "Konsole installed"           'command -v konsole'
    check "Konsole: profile"            '[ -f ~/.local/share/konsole/LinuxTechTips.profile ] && grep -q "DefaultProfile=LinuxTechTips.profile" ~/.config/konsolerc'
    check "Konsole: no title bar"       'grep -q "0cfb511f-485c-4364-b744-d5488ba808b5" <(kreadconfig6 --file kwinrulesrc --group General --key Order)'
    check "Konsole: toolbars hidden"    'grep -q "^State=" ~/.local/state/konsolestaterc'
    check "Konsole on F12"              'kreadconfig6 --file kglobalshortcutsrc --group services --group org.kde.konsole.desktop --key _launch | grep -q "^F12"'
    check "KRunner on Meta"             'kreadconfig6 --file kglobalshortcutsrc --group services --group org.kde.krunner.desktop --key _launch | grep -q "^Meta"'
    check "lock screen wallpaper"       'grep -q minecraft ~/.config/kscreenlockerrc'
    if systemctl is-enabled plasmalogin >/dev/null 2>&1; then
        check "login wallpaper"         'grep -q minecraft /etc/plasmalogin.conf'
    fi

    echo "==> Files"
    check "Workbench folder"            '[ -d ~/Workbench ]'
    check "Workbench icon"              'grep -q "Icon=folder-script" ~/Workbench/.directory'
    check "Workbench in Places"         'grep -q "file://$HOME/Workbench\"" ~/.local/share/user-places.xbel'
    check "Workbench is XDG Projects"   'grep -q "XDG_PROJECTS_DIR=\"\$HOME/Workbench\"" ~/.config/user-dirs.dirs'
    check "clangd config"               '[ -f ~/.config/clangd/config.yaml ]'
    check "Firefox user.js"             'ls ~/.var/app/org.mozilla.firefox/.mozilla/firefox/*/user.js || ls ~/.var/app/org.mozilla.firefox/config/mozilla/firefox/*/user.js || ls ~/.mozilla/firefox/*/user.js || ls ~/.config/mozilla/firefox/*/user.js'

    echo "==> Dev tools"
    check "~/.local/bin on PATH"        'case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) false ;; esac'
    for c in gh lua-language-server texlab; do
        check "$c installed" "command -v $c"
    done
    check "distrobox 'latex'"           'distrobox list | grep -qw latex'
    check "distrobox 'cdev'"            'distrobox list | grep -qw cdev'
    for c in latexmk zathura gcc g++ gdb make clangd; do
        check "$c exported" "[ -x ~/.local/bin/$c ]"
    done
fi

echo "==> GitHub"
check "SSH auth"                    'ssh -T -o BatchMode=yes -o ConnectTimeout=5 git@github.com 2>&1 | grep -q "successfully authenticated"'

echo
[ "$fails" -eq 0 ] && echo "All checks passed." || echo "$fails check(s) failed."
exit "$fails"
