# shellcheck shell=bash
# fzf-git.sh: git pickers for fzf (Ctrl-G Ctrl-B etc.), sourced by common/.exports.
component fzf_git all optional "fzf-git.sh"

FZF_GIT_DIR="$HOME/fzf-git.sh"

c_fzf_git_install () {
	clone https://github.com/junegunn/fzf-git.sh.git "$FZF_GIT_DIR"
}

c_fzf_git_update () {
	c_fzf_git_install && pull "$FZF_GIT_DIR"
}

c_fzf_git_check () {
	[ -f "$FZF_GIT_DIR/fzf-git.sh" ] && ok "installed" || warn "missing (dotfiles init --only fzf_git)"
}
