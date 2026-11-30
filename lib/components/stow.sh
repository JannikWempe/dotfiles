# shellcheck shell=bash
# Link the layers into $HOME with GNU Stow (lib/layers.sh).
component stow all required "Dotfile links (GNU Stow)"

c_stow_install () {
	link_layers
}

c_stow_check () {
	check_links
}
