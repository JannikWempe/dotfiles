# shellcheck shell=bash
# Output helpers, platform detection, and the component registry and runner.
# Everything here must run on macOS's /bin/bash 3.2.

# --- output -----------------------------------------------------------------

if [ -t 1 ]; then
	C_RESET=$'\033[0m' C_DIM=$'\033[2m' C_RED=$'\033[31m' C_GREEN=$'\033[32m' C_YELLOW=$'\033[33m' C_BLUE=$'\033[1;34m'
else
	C_RESET='' C_DIM='' C_RED='' C_GREEN='' C_YELLOW='' C_BLUE=''
fi

WARNINGS=0
FAILURES=0

say () { printf '%s\n' "$*"; }
info () { printf '%s==>%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
ok () { printf '  %s✓%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn () { printf '  %s⚠%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; WARNINGS=$((WARNINGS + 1)); }
fail () { printf '  %s✗%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; FAILURES=$((FAILURES + 1)); }
hint () { printf '    %s%s%s\n' "$C_DIM" "$*" "$C_RESET" >&2; }
indent () { sed 's/^/    /'; }
die () { printf '%serror:%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

has () { command -v "$1" >/dev/null 2>&1; }

# Run as root: directly when we are root (fresh servers), else through sudo.
as_root () {
	if [ "$(id -u)" -eq 0 ]; then
		"$@"
	else
		sudo "$@"
	fi
}

# Clone a repo once; later runs leave it alone (update steps pull).
clone () {
	[ -d "$2/.git" ] && return 0
	git clone --depth=1 -q "$1" "$2"
}

pull () {
	git -C "$1" pull --ff-only -q
}

# --- platform ---------------------------------------------------------------

# PLATFORM: macos | omarchy | debian | unsupported. DOTFILES_PLATFORM overrides
# it (tests).
detect_platform () {
	if [ -n "${DOTFILES_PLATFORM:-}" ]; then
		PLATFORM=$DOTFILES_PLATFORM
		return
	fi
	PLATFORM=unsupported
	case "$(uname -s)" in
		Darwin) PLATFORM=macos ;;
		Linux)
			if [ -d /usr/share/omarchy ]; then
				PLATFORM=omarchy
			elif [ -r /etc/os-release ] && grep -Eq '^ID(_LIKE)?=.*(debian|ubuntu)' /etc/os-release; then
				PLATFORM=debian
			fi
			;;
	esac
}

host_name () {
	local name
	name="$(uname -n)"
	echo "${name%%.*}"
}

os_release () {
	sed -n "s/^$1=//p" /etc/os-release | tr -d '"'
}

# --- components ---------------------------------------------------------------
#
# A component is one file in lib/components/<name>.sh that calls
#   component <name> "<platforms>" <mode> "<title>"
# platforms: "all" or a list of macos/omarchy/debian.
# mode: required (failure stops init/update; a failed check fails doctor),
#       optional (warn and continue), optin (only runs when named with --only).
# and defines any of these steps, optionally per platform (c_<name>_<step>_<platform>
# wins over c_<name>_<step>):
#   c_<name>_install   dotfiles init     must be safe to rerun
#   c_<name>_update    dotfiles update   falls back to install
#   c_<name>_check     dotfiles doctor   ok/warn/fail lines
#
# Run order: every component file must be listed here.
COMPONENT_ORDER="packages shell stow nvim_theme fzf_git tmux_plugins mise agents docker docker_rootless harden herdr macos_defaults omarchy_defaults gh_auth"

component () {
	printf -v "COMP_PLATFORMS_$1" '%s' "$2"
	printf -v "COMP_MODE_$1" '%s' "$3"
	printf -v "COMP_TITLE_$1" '%s' "$4"
}

comp_get () {
	local var="COMP_$1_$2"
	printf '%s' "${!var:-}"
}

load_components () {
	local file name
	for file in "$DOTFILES"/lib/components/*.sh; do
		name="$(basename "$file" .sh)"
		case " $COMPONENT_ORDER " in
			*" $name "*) ;;
			*) die "lib/components/$name.sh is missing from COMPONENT_ORDER in lib/core.sh" ;;
		esac
		# shellcheck source=/dev/null
		. "$file"
		[ -n "$(comp_get MODE "$name")" ] || die "lib/components/$name.sh does not call: component $name ..."
	done
	for name in $COMPONENT_ORDER; do
		[ -n "$(comp_get MODE "$name")" ] || die "component $name is listed in COMPONENT_ORDER but has no file"
	done
}

ONLY=""
SKIP=""

on_this_platform () {
	case " $(comp_get PLATFORMS "$1") " in
		*" all "* | *" $PLATFORM "*) return 0 ;;
	esac
	return 1
}

selected () {
	local name="$1"
	on_this_platform "$name" || return 1
	if [ -n "$ONLY" ]; then
		case ",$ONLY," in
			*",$name,"*) return 0 ;;
		esac
		return 1
	fi
	[ "$(comp_get MODE "$name")" = optin ] && return 1
	case ",$SKIP," in
		*",$name,"*) return 1 ;;
	esac
	return 0
}

validate_selection () {
	local name
	for name in $(echo "$ONLY,$SKIP" | tr ',' ' '); do
		[ -n "$(comp_get MODE "$name")" ] || die "unknown component '$name' (see: dotfiles components)"
	done
	for name in $(echo "$ONLY" | tr ',' ' '); do
		on_this_platform "$name" || warn "$name does not run on $PLATFORM"
	done
}

# Print the function for a component step on this platform, if there is one.
step_fn () {
	local fn
	for fn in "c_${1}_${2}_$PLATFORM" "c_${1}_$2"; do
		if declare -F "$fn" >/dev/null; then
			echo "$fn"
			return 0
		fi
	done
	return 1
}

DRY_RUN=false

# Run one step (install|update) of every selected component, in order.
run_components () {
	local step="$1" cmd="$2" name fn mode failed=""
	for name in $COMPONENT_ORDER; do
		selected "$name" || continue
		fn="$(step_fn "$name" "$step")" || fn=""
		if [ -z "$fn" ] && [ "$step" = update ]; then
			fn="$(step_fn "$name" install)" || fn=""
		fi
		[ -n "$fn" ] || continue
		mode="$(comp_get MODE "$name")"

		info "$(comp_get TITLE "$name") ${C_DIM}[$name]${C_RESET}"
		# Only the links can preview their changes; everything else just says what would run.
		if $DRY_RUN && [ "$name" != stow ]; then
			say "  would run $fn"
			continue
		fi
		if ! "$fn"; then
			if [ "$mode" = required ]; then
				fail "$name failed, stopping. Fix it, then: dotfiles $cmd --only $name"
				return 1
			fi
			warn "$name failed, continuing"
			failed="$failed,$name"
		fi
	done
	if [ -n "$failed" ]; then
		warn "failed: ${failed#,} (retry: dotfiles $cmd --only ${failed#,})"
		return 1
	fi
	return 0
}

# Run every selected check and print a summary. Fails when a required component
# has a failed check.
run_checks () {
	local name fn mode failures warnings critical=0 summary=""
	for name in $COMPONENT_ORDER; do
		selected "$name" || continue
		fn="$(step_fn "$name" check)" || continue
		mode="$(comp_get MODE "$name")"
		info "$(comp_get TITLE "$name") ${C_DIM}[$name]${C_RESET}"
		failures=$FAILURES
		warnings=$WARNINGS
		"$fn" || true
		if [ "$FAILURES" -gt "$failures" ] && [ "$mode" = required ]; then
			critical=$((critical + 1))
			summary="$summary ${C_RED}✗${C_RESET}$name"
		elif [ "$FAILURES" -gt "$failures" ] || [ "$WARNINGS" -gt "$warnings" ]; then
			summary="$summary ${C_YELLOW}⚠${C_RESET}$name"
		else
			summary="$summary ${C_GREEN}✓${C_RESET}$name"
		fi
	done
	printf '\n%s\n' "${summary# }"
	[ "$critical" -eq 0 ]
}
