# ~/.bashrc for Debian/Ubuntu servers (dotfiles/debian)

# Tools installed per user (mise, uv, ...); also needed by non-interactive shells
export PATH="$HOME/.local/bin:$PATH"

# If not running interactively, don't do anything else
[[ $- != *i* ]] && return

# History
shopt -s histappend checkwinsize
HISTCONTROL=ignoreboth
HISTSIZE=32768
HISTFILESIZE=$HISTSIZE

# Completion
if [[ -z ${BASH_COMPLETION_VERSINFO:-} && -f /usr/share/bash-completion/bash_completion ]]; then
  source /usr/share/bash-completion/bash_completion
fi

# Prompt: user@host:cwd (git branch)
__git_branch() { git branch --show-current 2>/dev/null | sed 's/.*/ (&)/'; }
PS1='\[\e[1;32m\]\u@\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0;33m\]$(__git_branch)\[\e[0m\]\$ '

# fzf key bindings (Ctrl-R, Ctrl-T, Alt-C)
[[ -f /usr/share/doc/fzf/examples/key-bindings.bash ]] && source /usr/share/doc/fzf/examples/key-bindings.bash

# zoxide as cd
command -v zoxide >/dev/null && eval "$(zoxide init --cmd cd bash)"

# Mine, shared with macOS and Omarchy (dotfiles/common)
source ~/.exports
source ~/.functions
source ~/.aliases

[[ -f "$HOME/.local/bin/env" ]] && source "$HOME/.local/bin/env"

# Machine-local additions (not tracked)
[[ -f ~/.bashrc.local ]] && source ~/.bashrc.local

# Activate mise last so its tool paths win over everything above
command -v mise >/dev/null && eval "$(mise activate bash)"
