# shellcheck shell=bash
# tmux plugin manager + the plugins in non-omarchy/.config/tmux/tmux.conf.
# Omarchy uses its own tmux config, without plugins.
component tmux_plugins "macos debian" optional "tmux plugins"

TPM_DIR="$HOME/.config/tmux/plugins/tpm"

c_tmux_plugins_install () {
	has tmux || { warn "tmux is not installed"; return 1; }
	clone https://github.com/tmux-plugins/tpm "$TPM_DIR" && "$TPM_DIR/bin/install_plugins" >/dev/null
}

c_tmux_plugins_update () {
	c_tmux_plugins_install && "$TPM_DIR/bin/update_plugins" all >/dev/null
}

c_tmux_plugins_check () {
	[ -f "$TPM_DIR/tpm" ] && ok "tpm is installed" || warn "tpm is missing (dotfiles init --only tmux_plugins)"
}
