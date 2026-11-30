# shellcheck shell=bash
# git uses gh for GitHub HTTPS credentials (~/.config/git/platform.gitconfig).
component gh_auth all optional "GitHub CLI login"

c_gh_auth_check () {
	if ! has gh; then
		warn "gh is not installed"
	elif gh auth status >/dev/null 2>&1; then
		ok "logged in"
	else
		warn "not logged in (run: gh auth login)"
	fi
}
