# shellcheck shell=bash
# Assertions for the container tests. Tests run as user u in ~/dotfiles, a copy
# of the repo (with a fresh git history) so tests can change it.

PASSED=0
FAILED=0

pass () { PASSED=$((PASSED + 1)); printf '  \033[32mPASS\033[0m %s\n' "$*"; }
nope () { FAILED=$((FAILED + 1)); printf '  \033[31mFAIL\033[0m %s\n' "$*"; }
step () { printf '\n\033[1m-- %s\033[0m\n' "$*"; }

# Run as the test user in the repo copy, output to $OUT (and shown indented)
as_u () {
	OUT="$(su - u -c "cd ~/dotfiles && $*" 2>&1)"
	CODE=$?
	printf '%s\n' "$OUT" | sed 's/^/    | /'
	return $CODE
}

expect_ok () { if as_u "$1"; then pass "$2"; else nope "$2 (exit $CODE)"; fi; }
expect_fail () { if as_u "$1"; then nope "$2 (expected failure)"; else pass "$2"; fi; }
expect_out () { if printf '%s' "$OUT" | grep -q -- "$1"; then pass "$2"; else nope "$2 (no '$1' in output)"; fi; }

# The link at ~/$1 resolves into the repo at $2
expect_link () {
	local target="/home/u/$1" want="/home/u/dotfiles/$2"
	if [ -L "$target" ] && [ "$(readlink -f "$target")" = "$(readlink -f "$want")" ]; then
		pass "~/$1 -> $2"
	else
		nope "~/$1 -> $2 (is: $(ls -ld "$target" 2>&1))"
	fi
}

expect_real_dir () {
	if [ -d "/home/u/$1" ] && [ ! -L "/home/u/$1" ]; then pass "~/$1 is a real directory"; else nope "~/$1 is a real directory ($(ls -ld "/home/u/$1" 2>&1))"; fi
}

expect_true () { if eval "$1"; then pass "$2"; else nope "$2"; fi; }

copy_repo () {
	cp -a /src /home/u/dotfiles
	rm -rf /home/u/dotfiles/.git
	chown -R u: /home/u/dotfiles
	su - u -c 'cd ~/dotfiles && git init -q && git config user.email t@t && git config user.name t && git add -A && git commit -qm init'
}

finish () {
	printf '\n%s passed, %s failed\n' "$PASSED" "$FAILED"
	[ "$FAILED" -eq 0 ]
}
