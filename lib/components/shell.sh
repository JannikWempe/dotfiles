# shellcheck shell=bash
# Login shell. macOS: zsh with oh-my-zsh and powerlevel10k (macos/.zshrc).
# Debian: bash (debian/.bashrc). Omarchy: bash already, nothing to do.
component shell "macos debian" required "Shell"

ZSH_DIR="$HOME/.oh-my-zsh"
ZSH_CUSTOM_DIR="${ZSH_CUSTOM:-$ZSH_DIR/custom}"
ZSH_PLUGINS="https://github.com/romkatv/powerlevel10k.git themes/powerlevel10k
https://github.com/zsh-users/zsh-syntax-highlighting.git plugins/zsh-syntax-highlighting
https://github.com/zsh-users/zsh-completions.git plugins/zsh-completions"

c_shell_install_macos () {
	local url dir
	if [ ! -d "$ZSH_DIR" ]; then
		RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" || return 1
	fi
	while read -r url dir; do
		clone "$url" "$ZSH_CUSTOM_DIR/$dir" || return 1
	done <<<"$ZSH_PLUGINS"
}

c_shell_update_macos () {
	local url dir
	ZSH="$ZSH_DIR" zsh "$ZSH_DIR/tools/upgrade.sh" || warn "oh-my-zsh upgrade failed"
	while read -r url dir; do
		pull "$ZSH_CUSTOM_DIR/$dir" || warn "updating $dir failed"
	done <<<"$ZSH_PLUGINS"
}

c_shell_check_macos () {
	local url dir
	[ -d "$ZSH_DIR" ] && ok "oh-my-zsh is installed" || fail "oh-my-zsh is missing (dotfiles init --only shell)"
	while read -r url dir; do
		[ -d "$ZSH_CUSTOM_DIR/$dir" ] || warn "$dir is missing (dotfiles init --only shell)"
	done <<<"$ZSH_PLUGINS"
}

login_shell () {
	getent passwd "$(id -un)" | cut -d: -f7
}

# /bin/bash and /usr/bin/bash are the same binary on merged-/usr systems
# (Ubuntu, Debian 12+), so any bash counts.
login_shell_is_bash () {
	case "$(login_shell)" in */bash) return 0 ;; esac
	return 1
}

c_shell_install_debian () {
	login_shell_is_bash && return 0
	as_root chsh -s "$(command -v bash)" "$(id -un)"
}

c_shell_check_debian () {
	if login_shell_is_bash; then
		ok "login shell is bash"
	else
		fail "login shell is $(login_shell), not bash (dotfiles init --only shell)"
	fi
}
