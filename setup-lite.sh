cd "$(dirname "$0")"

cp tmux/.tmux.conf ~/
cp git/.gitconfig ~/
mkdir -p ~/.config/nvim
cp -r nvim-lite/. ~/.config/nvim/
