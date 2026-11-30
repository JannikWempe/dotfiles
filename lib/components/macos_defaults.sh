# shellcheck shell=bash
# macOS system settings (scripts/macos-defaults.sh). Opt-in, it changes a lot:
# dotfiles init --only macos_defaults
component macos_defaults "macos" optin "macOS defaults"

c_macos_defaults_install () {
	"$DOTFILES/scripts/macos-defaults.sh"
}
