# NEOVIM SETUP GUIDE

Beyond this directory, NVIM requires:
- ripgrep and fd-find (for Telescope)
- a Nerd Font in the terminal (for file icons)

Plugins download on their own the first time nvim starts.

## TROUBLESHOOTING

### NVIM needs to be version >= 0.12

The plugin manager (`vim.pack`) is built into nvim 0.12 and later.

### Checking package status

:checkhealth <plugin_name>
