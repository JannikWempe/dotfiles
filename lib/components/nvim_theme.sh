# shellcheck shell=bash
# Neovim follows the Omarchy theme: lua/plugins/theme.lua links to the current
# theme's neovim.lua, as in Omarchy's own nvim config. The link is machine-local
# (gitignored), so macOS and servers keep LazyVim's default colorscheme.
component nvim_theme "omarchy" optional "Neovim follows the Omarchy theme"

NVIM_THEME_LINK="$HOME/.config/nvim/lua/plugins/theme.lua"
NVIM_THEME_TARGET="$HOME/.local/state/omarchy/current/theme/neovim.lua"

c_nvim_theme_install () {
	[ "$(readlink "$NVIM_THEME_LINK" 2>/dev/null)" = "$NVIM_THEME_TARGET" ] && return 0
	[ -d "$(dirname "$NVIM_THEME_LINK")" ] || { warn "no ~/.config/nvim/lua/plugins (link the layers first)"; return 1; }
	ln -sfn "$NVIM_THEME_TARGET" "$NVIM_THEME_LINK"
}

c_nvim_theme_check () {
	if [ "$(readlink "$NVIM_THEME_LINK" 2>/dev/null)" != "$NVIM_THEME_TARGET" ]; then
		warn "theme.lua does not link to the Omarchy theme (dotfiles init --only nvim_theme)"
	elif [ ! -f "$NVIM_THEME_TARGET" ]; then
		warn "the current Omarchy theme has no neovim.lua (omarchy theme set <name>)"
	else
		ok "linked to the current Omarchy theme"
	fi
}
