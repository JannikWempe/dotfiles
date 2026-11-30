# shellcheck shell=bash
# Package lists in packages/: Brewfile (macOS), omarchy.txt, debian.txt (one
# package per line, # comments). `dotfiles package` edits them.

package_list () {
	case "$PLATFORM" in
		macos) echo "$DOTFILES/packages/Brewfile" ;;
		omarchy) echo "$DOTFILES/packages/omarchy.txt" ;;
		debian) echo "$DOTFILES/packages/debian.txt" ;;
		*) die "no package list for $PLATFORM" ;;
	esac
}

# Package names of a .txt list
read_list () {
	sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$1"
}

package_installed () {
	case "$PLATFORM" in
		omarchy) pacman -Q "$1" >/dev/null 2>&1 ;;
		debian) dpkg -s "$1" >/dev/null 2>&1 ;;
	esac
}

# Names from a .txt list that are not installed
missing_packages () {
	local pkg
	for pkg in $(read_list "$1"); do
		package_installed "$pkg" || echo "$pkg"
	done
}

package_install () {
	case "$PLATFORM" in
		macos)
			if [ "${CASK:-false}" = true ]; then brew install --cask "$@"; else brew install "$@"; fi
			;;
		omarchy) omarchy-pkg-add "$@" ;;
		debian) as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@" ;;
	esac
}

list_has () {
	if [ "$PLATFORM" = macos ]; then
		grep -Eq "^(brew|cask) \"$1\"" "$2"
	else
		read_list "$2" | grep -qx "$1"
	fi
}

cmd_package () {
	local action="${1:-}" list pkg
	shift || true
	CASK=false
	case " $* " in
		*" --cask "*) CASK=true ;;
	esac
	list="$(package_list)"
	case "$action" in
		add)
			[ $# -gt 0 ] || die "usage: dotfiles package add <package...> [--cask]"
			for pkg in "$@"; do
				[ "$pkg" = --cask ] && continue
				package_install "$pkg" || die "installing $pkg failed, list unchanged"
				if list_has "$pkg" "$list"; then
					say "$pkg is already in $(basename "$list")"
				elif [ "$PLATFORM" = macos ]; then
					if $CASK; then echo "cask \"$pkg\"" >>"$list"; else echo "brew \"$pkg\"" >>"$list"; fi
					say "added $pkg to $(basename "$list")"
				else
					echo "$pkg" >>"$list"
					say "added $pkg to $(basename "$list")"
				fi
			done
			;;
		remove)
			[ $# -gt 0 ] || die "usage: dotfiles package remove <package...>"
			for pkg in "$@"; do
				[ "$pkg" = --cask ] && continue
				list_has "$pkg" "$list" || { say "$pkg is not in $(basename "$list")"; continue; }
				if [ "$PLATFORM" = macos ]; then
					grep -Ev "^(brew|cask) \"$pkg\"" "$list" >"$list.tmp"
				else
					grep -Ev "^[[:space:]]*$pkg([[:space:]]|#|$)" "$list" >"$list.tmp"
				fi
				mv "$list.tmp" "$list"
				say "removed $pkg from $(basename "$list") (still installed; uninstall it yourself if you want)"
			done
			;;
		list)
			if [ "$PLATFORM" = macos ]; then
				brew bundle list --all --file="$list"
			else
				for pkg in $(read_list "$list"); do
					if package_installed "$pkg"; then ok "$pkg"; else warn "$pkg (not installed)"; fi
				done
			fi
			;;
		*) die "usage: dotfiles package add|remove|list" ;;
	esac
}
