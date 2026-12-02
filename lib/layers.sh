# shellcheck shell=bash
# Layers: directories that mirror $HOME (common/, non-omarchy/, macos/, omarchy/,
# debian/, hosts/<hostname>/), linked into $HOME with GNU Stow. A file lives in exactly
# one layer; stow refuses overlaps.
#
# Before stow runs, every directory a layer contains is created as a real
# directory in $HOME, so stow links file by file and app runtime files (tmux
# plugins, lazygit state, Omarchy's files in ~/.config/hypr) never land in this
# repo. Only FOLD_DIRS are linked as whole directories: the app writes files
# there that we track (lazy-lock.json, yazi packages), or replaces a linked
# file on save (Karabiner rewrites karabiner.json atomically).

FOLD_DIRS=".config/nvim .config/yazi .config/karabiner"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
# Where Omarchy keeps the defaults it seeds new users with (overridable for tests)
SKEL="${DOTFILES_SKEL:-/etc/skel}"

active_layers () {
	echo common
	# Configs Omarchy ships its own, integrated version of (tmux, btop)
	[ "$PLATFORM" = omarchy ] || echo non-omarchy
	case "$PLATFORM" in
		macos | omarchy | debian) echo "$PLATFORM" ;;
	esac
	if [ -d "$DOTFILES/hosts/$(host_name)" ]; then
		echo "hosts/$(host_name)"
	fi
}

is_fold_dir () {
	case " $FOLD_DIRS " in
		*" $1 "*) return 0 ;;
	esac
	return 1
}

# Print "<layer>\0<path>\0" for every entry of the active layers that gets its
# own link: files, symlinks, and FOLD_DIRS as a whole.
layer_entries () {
	local layer dir path rel fold inside
	for layer in $(active_layers); do
		dir="$DOTFILES/$layer"
		find "$dir" -mindepth 1 \( -type d -o -type f -o -type l \) ! -name .DS_Store -print0 | sort -z |
			while IFS= read -r -d '' path; do
				rel="${path#"$dir"/}"
				inside=false
				for fold in $FOLD_DIRS; do
					case "$rel" in
						"$fold"/*) inside=true ;;
					esac
				done
				$inside && continue
				if [ -d "$path" ] && [ ! -L "$path" ] && ! is_fold_dir "$rel"; then
					continue
				fi
				printf '%s\0%s\0' "$layer" "$rel"
			done
	done
}

# Absolute target of a symlink, resolving relative links (stow makes those).
# The target's directory may be gone (git drops a directory with its last
# file), so resolve its nearest existing parent and append the rest.
resolve_link () {
	local dest dir rest
	dest="$(readlink "$1")"
	case "$dest" in
		/*) ;;
		*) dest="$(dirname "$1")/$dest" ;;
	esac
	dir="$(dirname "$dest")"
	rest="$(basename "$dest")"
	while [ ! -d "$dir" ] && [ "$dir" != / ] && [ "$dir" != . ]; do
		rest="$(basename "$dir")/$rest"
		dir="$(dirname "$dir")"
	done
	if dir="$(cd "$dir" 2>/dev/null && pwd -P)"; then
		echo "${dir%/}/$rest"
	else
		echo "$dest"
	fi
}

points_into_repo () {
	[ -L "$1" ] || return 1
	case "$(resolve_link "$1")" in
		"$DOTFILES"/*) return 0 ;;
	esac
	return 1
}

run () {
	local IFS=' ' # callers may have changed IFS (prepare_parents splits paths on /)
	if $DRY_RUN; then
		say "  would: $*"
	else
		"$@"
	fi
}

# What link_layers moved aside or removed in this run, so a run that fails
# before stow has linked everything puts it all back (undo_prepare) instead of
# leaving configs missing. Records are "<mv|ln>\0<from>\0<target>\0".
JOURNAL=""

journal () {
	$DRY_RUN && return 0
	[ -n "$JOURNAL" ] || return 0
	printf '%s\0%s\0%s\0' "$1" "$2" "$3" >>"$JOURNAL"
}

backup () {
	local backup
	backup="$1.bak.$(date +%s)"
	say "  backing up ${1#"$HOME"/} -> $(basename "$backup")"
	run mv "$1" "$backup" && journal mv "$backup" "$1"
}

# Put back what this run moved aside (backups) or removed (old links into the
# repo). A link stow made in the meantime gives way; anything else is reported.
undo_prepare () {
	local kind from target
	[ -n "$JOURNAL" ] && [ -s "$JOURNAL" ] || return 0
	say "  putting back what was moved aside"
	while IFS= read -r -d '' kind && IFS= read -r -d '' from && IFS= read -r -d '' target; do
		if [ -L "$target" ] && points_into_repo "$target"; then
			rm "$target"
		fi
		if [ -e "$target" ] || [ -L "$target" ]; then
			fail "could not put back ${target#"$HOME"/}: something is in the way (was: $from)"
			continue
		fi
		case "$kind" in
			mv) mv "$from" "$target" && say "  restored ${target#"$HOME"/}" ;;
			ln) ln -s "$from" "$target" && say "  restored link ${target#"$HOME"/}" ;;
		esac
	done <"$JOURNAL"
}

# Make the parent directories of $1 real directories. A parent that links into
# this repo is left over from an older layout and gets replaced; any other
# linked parent belongs to someone else.
prepare_parents () {
	local rel parent="$HOME" part
	rel="$(dirname "${1#"$HOME"/}")"
	[ "$rel" = "." ] && return 0
	local IFS=/
	for part in $rel; do
		parent="$parent/$part"
		if [ -L "$parent" ]; then
			if points_into_repo "$parent"; then
				say "  replacing old directory link ${parent#"$HOME"/}"
				run rm "$parent"
			else
				fail "skipping ${1#"$HOME"/}: ${parent#"$HOME"/} is a link not managed here"
				return 1
			fi
		fi
		if [ ! -d "$parent" ]; then
			if [ -e "$parent" ]; then
				fail "skipping ${1#"$HOME"/}: ${parent#"$HOME"/} is not a directory"
				return 1
			fi
			run mkdir "$parent"
		fi
	done
}

# Clear the way for stow: files Omarchy or an installer put there are backed
# up, links into this repo that stow doesn't own (older layouts) are removed.
prepare_target () {
	local src="$DOTFILES/$1/$2" target="$HOME/$2"
	prepare_parents "$target" || return 1
	if [ -L "$target" ]; then
		[ "$(resolve_link "$target")" = "$src" ] && return 0
		if points_into_repo "$target"; then
			local dest
			dest="$(readlink "$target")"
			run rm "$target" && journal ln "$dest" "$target"
		else
			backup "$target"
		fi
	elif [ -e "$target" ]; then
		backup "$target"
	fi
}

# Remove dangling links into this repo (files that moved or were deleted).
prune_links () {
	local link
	{
		find "$HOME" -maxdepth 1 -type l -print0
		[ -d "$HOME/.config" ] && find "$HOME/.config" -maxdepth 8 -type l -print0
		[ -d "$HOME/.local/bin" ] && find "$HOME/.local/bin" -maxdepth 1 -type l -print0
	} | while IFS= read -r -d '' link; do
		if [ ! -e "$link" ] && points_into_repo "$link"; then
			say "  removing stale link ${link#"$HOME"/}"
			run rm "$link"
		fi
	done
}

stow_layers () {
	local layer plain="" hosts=""
	for layer in $(active_layers); do
		case "$layer" in
			hosts/*) hosts="$hosts ${layer#hosts/}" ;;
			*) plain="$plain $layer" ;;
		esac
	done
	# All plain layers in one call, so stow reports files that are in two of them.
	# A dry run only names the commands: `stow -n` would trip over the files the
	# real run backs up first.
	# shellcheck disable=SC2086
	run stow -R -d "$DOTFILES" -t "$HOME" --ignore='\.DS_Store' $plain || return 1
	if [ -n "$hosts" ]; then
		# shellcheck disable=SC2086
		run stow -R -d "$DOTFILES/hosts" -t "$HOME" --ignore='\.DS_Store' $hosts
	fi
}

# git writes `git config --global` changes (safe.directory, credentials) to
# ~/.gitconfig when it exists. It stays local so those never reach the repo;
# the shared config is ~/.config/git/config.
ensure_local_gitconfig () {
	[ -e "$HOME/.gitconfig" ] || [ -L "$HOME/.gitconfig" ] && return 0
	say "  creating machine-local ~/.gitconfig"
	$DRY_RUN && return 0
	cat >"$HOME/.gitconfig" <<'EOF'
# Machine-local git config, not tracked. Shared settings live in
# ~/.config/git/config (dotfiles). `git config --global` writes here.
EOF
}

link_layers () {
	local layer rel status=0
	has stow || { fail "GNU Stow is not installed (dotfiles init --only packages)"; return 1; }
	say "  layers: $(active_layers | tr '\n' ' ')"

	prune_links
	JOURNAL="$(mktemp "${TMPDIR:-/tmp}/dotfiles-link.XXXXXX")" || return 1
	while IFS= read -r -d '' layer && IFS= read -r -d '' rel; do
		prepare_target "$layer" "$rel" || status=1
	done < <(layer_entries)
	if [ $status -eq 0 ] && ! stow_layers; then
		fail "stow failed (a file in two layers? see above)"
		status=1
	fi
	[ $status -eq 0 ] || undo_prepare
	rm -f "$JOURNAL"
	JOURNAL=""
	[ $status -eq 0 ] || return 1
	$DRY_RUN && return 0

	ensure_local_gitconfig
	while IFS= read -r -d '' layer && IFS= read -r -d '' rel; do
		record_default "$rel"
	done < <(layer_entries)
	ok "linked"
}

# Report every entry that is not linked to the repo, with a way out.
check_links () {
	local layer rel src target dupes failures=$FAILURES
	has stow || fail "GNU Stow is not installed (dotfiles init --only packages)"

	dupes="$(layer_entries | tr '\0' '\n' | awk 'NR % 2 == 0 && seen[$0]++ { print }')"
	if [ -n "$dupes" ]; then
		fail "in more than one layer (a file may live in one layer only):"
		say "$dupes" | indent >&2
	fi

	while IFS= read -r -d '' layer && IFS= read -r -d '' rel; do
		src="$DOTFILES/$layer/$rel"
		target="$HOME/$rel"
		if [ -L "$target" ] && [ "$(resolve_link "$target")" = "$src" ]; then
			continue
		elif [ ! -e "$target" ] && [ ! -L "$target" ]; then
			fail "~/$rel is not linked"
			hint "run: dotfiles link"
		elif [ -L "$target" ]; then
			fail "~/$rel points to $(resolve_link "$target"), not to $layer/"
			hint "run: dotfiles link"
		elif [ -f "$target" ] && [ -f "$src" ]; then
			fail "~/$rel was replaced by a regular file (an update or an app's atomic save):"
			diff -u "$src" "$target" | indent >&2
			hint "keep this version: dotfiles adopt ~/$rel    keep the repo's: rm ~/$rel && dotfiles link"
		else
			fail "~/$rel exists but is not linked to $layer/"
			hint "run: dotfiles link (backs it up first)"
		fi
	done < <(layer_entries)

	if [ "$FAILURES" -eq "$failures" ]; then
		ok "every file of $(active_layers | tr '\n' ' ')is linked"
	fi
	if [ -n "$(git -C "$DOTFILES" status --porcelain 2>/dev/null)" ]; then
		warn "uncommitted changes in $DOTFILES:"
		git -C "$DOTFILES" status --short | indent >&2
	fi
}

# Copy a live file into the repo and link it. A managed file (replaced by an
# update) updates the repo copy; a new one goes into the given layer.
adopt () {
	local file="${1:-}" layer="${2:-}" abs real_dir rel src="" l
	[ -n "$file" ] || die "usage: dotfiles adopt <file> [layer]"
	if [ -L "$file" ] || [ ! -f "$file" ]; then
		die "$file must be a regular file (symlinks and directories can't be adopted)"
	fi
	real_dir="$(cd "$(dirname "$file")" && pwd -P)"
	case "$real_dir/" in
		"$DOTFILES"/*) die "$file already lives in the repo (through a linked directory)" ;;
	esac
	abs="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
	case "$abs" in
		"$HOME"/*) rel="${abs#"$HOME"/}" ;;
		*) die "$file is not inside \$HOME" ;;
	esac

	for l in $(active_layers); do
		[ -e "$DOTFILES/$l/$rel" ] && src="$DOTFILES/$l/$rel"
	done
	if [ -n "$src" ] && [ -z "$layer" ]; then
		say "updating ${src#"$DOTFILES"/} from ~/$rel"
	else
		layer="${layer:-$PLATFORM}"
		[ -n "$src" ] && die "~/$rel is already managed in ${src#"$DOTFILES"/}"
		src="$DOTFILES/$layer/$rel"
		say "moving ~/$rel into $layer/"
		mkdir -p "$(dirname "$src")"
	fi
	if [ -n "$layer" ] && ! active_layers | grep -qx "$layer"; then
		cp "$abs" "$src" || return 1
		warn "$layer is not active on this machine: copied to $layer/, ~/$rel stays as it is"
		return 0
	fi
	cp "$abs" "$src" && rm "$abs" || return 1
	link_layers >/dev/null && say "linked ~/$rel -> ${src#"$DOTFILES"/}"
}

# --- Omarchy defaults ---------------------------------------------------------
# For every file we override, remember the Omarchy default we last reviewed so
# doctor can say when an update changed it.

record_default () {
	local skel="$SKEL/$1" copy="$STATE_DIR/skel/$1"
	[ -f "$skel" ] || return 0
	[ -e "$copy" ] && return 0
	mkdir -p "$(dirname "$copy")" && cp "$skel" "$copy"
}

check_defaults () {
	local layer rel changed=0
	while IFS= read -r -d '' layer && IFS= read -r -d '' rel; do
		[ -f "$SKEL/$rel" ] || continue
		if [ ! -e "$STATE_DIR/skel/$rel" ]; then
			record_default "$rel"
		elif ! cmp -s "$STATE_DIR/skel/$rel" "$SKEL/$rel"; then
			fail "Omarchy changed its default for ~/$rel, which you override in $layer/:"
			diff -u "$STATE_DIR/skel/$rel" "$SKEL/$rel" | indent >&2
			changed=1
		fi
	done < <(layer_entries)
	if [ $changed -eq 0 ]; then
		ok "no Omarchy default changed for the files you override"
	else
		hint "take over what you want, then: dotfiles ack"
	fi
}

ack_defaults () {
	local layer rel
	while IFS= read -r -d '' layer && IFS= read -r -d '' rel; do
		[ -f "$SKEL/$rel" ] || continue
		mkdir -p "$(dirname "$STATE_DIR/skel/$rel")" && cp "$SKEL/$rel" "$STATE_DIR/skel/$rel"
	done < <(layer_entries)
	say "current Omarchy defaults marked as reviewed"
}
