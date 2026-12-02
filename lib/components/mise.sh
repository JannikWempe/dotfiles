# shellcheck shell=bash
# Language runtimes from common/.config/mise/conf.d/dotfiles.toml (~/.config/mise/config.toml
# stays machine-local for `mise use --global`). mise itself comes from
# the Brewfile (macOS) or Omarchy; on Debian it is installed here, together with
# tools apt has no recent versions of (machine-local config.local.toml).
component mise all optional "mise tools"

mise_bin () {
	command -v mise 2>/dev/null || echo "$HOME/.local/bin/mise"
}

c_mise_install_debian () {
	if [ ! -x "$(mise_bin)" ]; then
		curl -fsSL https://mise.run | sh || return 1
	fi
	"$(mise_bin)" use --yes --path "$HOME/.config/mise/config.local.toml" \
		neovim@latest lazygit@latest yazi@latest tree-sitter@latest || return 1
	"$(mise_bin)" install --yes
}

c_mise_install () {
	"$(mise_bin)" install --yes
}

c_mise_update_omarchy () {
	ok "updated by omarchy update"
}

c_mise_update () {
	"$(mise_bin)" upgrade --global
}

c_mise_check () {
	[ -x "$(mise_bin)" ] && ok "mise is installed" || fail "mise is not installed"
}
