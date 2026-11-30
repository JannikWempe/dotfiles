# The first block mirrors Omarchy's /etc/skel/.bashrc. `./dotfiles check`
# (run after every `omarchy update`) shows a diff when Omarchy changes it.

# Omarchy environment (OMARCHY_PATH + PATH), needed even for non-interactive shells
[[ -r /usr/share/omarchy/default/bash/env-bootstrap ]] && source /usr/share/omarchy/default/bash/env-bootstrap

# If not running interactively, don't do anything else (leave this above the rc source)
[[ $- != *i* ]] && return

# All the default Omarchy aliases and functions
# (don't mess with these directly, just overwrite them here!)
source "$OMARCHY_PATH/default/bash/rc"

# ---------------------------------------------------------------------------
# Mine, shared with macOS (zsh) and servers (dotfiles/common)
# Omarchy's rc already sets up starship, zoxide (cd), mise, fzf key bindings,
# bash-completion and history.
# ---------------------------------------------------------------------------

source ~/.exports
source ~/.functions
source ~/.aliases

# Machine-local additions (not tracked)
[[ -f ~/.bashrc.local ]] && source ~/.bashrc.local
