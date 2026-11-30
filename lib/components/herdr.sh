# shellcheck shell=bash
# herdr plugins. Opt-in: needs a running, version-matching herdr server.
# Run inside herdr: dotfiles init --only herdr
component herdr all optin "herdr plugins"

HERDR_PLUGINS="thanhdat77/herdr-navigator JanTvrdik/herdr-command-palette devashish2203/herdr-worktrunk"

c_herdr_install () {
	local plugin
	has herdr || { warn "herdr is not installed"; return 1; }
	for plugin in $HERDR_PLUGINS; do
		herdr plugin install "$plugin" --yes || return 1
	done
}
