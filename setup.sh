#!/usr/bin/bash

cp -r nvim var/yakuakerc ~/.config/
cp tmux/.tmux.conf ~

sudo dnf install neovim clangd ripgrep fd-find gvfs tmux yakuake

sudo systemctl enable --now sshd
