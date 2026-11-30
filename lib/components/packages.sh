# shellcheck shell=bash
# System packages from packages/. Updating uses each system's own updater; on
# Omarchy that is `omarchy update`, which also snapshots, runs migrations,
# updates the coding agents and mise tools. Never pacman -Syu there.
component packages "macos omarchy debian" required "System packages"

c_packages_install_macos () {
	if ! has brew; then
		/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || return 1
		eval "$(/opt/homebrew/bin/brew shellenv)"
	fi
	brew bundle --file="$DOTFILES/packages/Brewfile"
}

c_packages_update_macos () {
	brew update && brew upgrade || return 1
	if brew cu --help >/dev/null 2>&1; then
		brew cu -a -f -y --no-brew-update || warn "brew cu failed"
	fi
	brew cleanup
}

c_packages_check_macos () {
	has brew || { fail "Homebrew is not installed"; return; }
	if brew bundle check --file="$DOTFILES/packages/Brewfile" >/dev/null 2>&1; then
		ok "everything in the Brewfile is installed"
	else
		warn "not everything in the Brewfile is installed (dotfiles init --only packages):"
		brew bundle check --verbose --file="$DOTFILES/packages/Brewfile" 2>&1 | indent >&2
	fi
}

c_packages_install_omarchy () {
	# shellcheck disable=SC2046
	omarchy-pkg-add $(read_list "$DOTFILES/packages/omarchy.txt")
}

c_packages_update_omarchy () {
	omarchy-update
}

c_packages_install_debian () {
	as_root apt-get update -qq || return 1
	# shellcheck disable=SC2046
	as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq $(read_list "$DOTFILES/packages/debian.txt") || return 1
	# Debian ships fd and bat under other names
	if ! has fd && has fdfind; then as_root ln -sfn "$(command -v fdfind)" /usr/local/bin/fd; fi
	if ! has bat && has batcat; then as_root ln -sfn "$(command -v batcat)" /usr/local/bin/bat; fi
	return 0
}

c_packages_update_debian () {
	as_root apt-get update -qq &&
		as_root env DEBIAN_FRONTEND=noninteractive apt-get upgrade -y &&
		as_root apt-get autoremove -y -qq &&
		as_root apt-get clean || return 1
	if [ -f /var/run/reboot-required ]; then warn "reboot required"; fi
}

c_packages_check () {
	local missing
	missing="$(missing_packages "$(package_list)")"
	if [ -z "$missing" ]; then
		ok "everything in $(basename "$(package_list)") is installed"
	else
		warn "not installed (dotfiles init --only packages): $(echo "$missing" | tr '\n' ' ')"
	fi
}
