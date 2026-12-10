#!/usr/bin/bash

git clone https://github.com/jake82920/config

cd config
cp nvim var/yakuakerc ~/.config/
cp tmux/.tmux.conf ~

sudo dnf install neovim clangd ripgrep fd-find gvfs tmux yakuake

sudo systemctl enable --now sshd
