# Neovim

Needs Neovim 0.12 or newer (for `vim.pack`), ripgrep and fd. On Aurora,
`setup.sh` gets these from Homebrew.

Language servers start only when installed, so the same config works on any
machine:

| Server | Provides | On Aurora |
|---|---|---|
| lua-language-server | Lua | Homebrew |
| texlab | LaTeX | Homebrew |
| clangd | C, C++, CUDA | distrobox `cdev` |
| lf | Lingua Franca | `java` plus the jar in `~/.local/share/nvim/lf-lsp/` |

vimtex compiles with `latexmk` and views with `zathura`, both from the
`latex` distrobox.

Check a plugin with `:checkhealth <plugin_name>`.
