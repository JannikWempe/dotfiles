# shellcheck shell=bash
# Which Omarchy defaults (/etc/skel) changed for files the dotfiles override.
# Runs after every `omarchy update` through the post-update hook.
component omarchy_defaults "omarchy" optional "Omarchy defaults you override"

c_omarchy_defaults_check () {
	check_defaults
}
