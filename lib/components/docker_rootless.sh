# shellcheck shell=bash
# Rootless Docker on Omarchy: the daemon runs as your user (systemd user
# service), so Docker access is not root, as with the VM on macOS. Same docker
# CLI, compose and buildx as everywhere else. The root daemon is turned off.
# DOCKER_HOST comes from omarchy/.config/uwsm/env.d/20-docker-rootless for the
# desktop session; the "rootless" context covers the rest (ssh, cron, units).
# Linger keeps the daemon running without a login, for unattended agents.
# https://docs.docker.com/engine/security/rootless/
component docker_rootless "omarchy" optional "Rootless Docker"

DOCKER_ROOTLESS_SOCK="/run/user/$(id -u)/docker.sock"

c_docker_rootless_install () {
	omarchy-pkg-aur-add docker-rootless-extras || return 1
	if systemctl is-enabled --quiet docker.socket 2>/dev/null || systemctl is-active --quiet docker.service 2>/dev/null; then
		as_root systemctl disable --now docker.socket docker.service || return 1
	fi
	systemctl --user daemon-reload &&
		systemctl --user enable --now docker.socket || return 1
	if [ "$(loginctl show-user "$(id -un)" -p Linger --value 2>/dev/null)" != yes ]; then
		loginctl enable-linger || return 1
	fi
	if ! docker context inspect rootless >/dev/null 2>&1; then
		docker context create rootless --description "Rootless Docker (user daemon)" \
			--docker "host=unix://$DOCKER_ROOTLESS_SOCK" >/dev/null || return 1
	fi
	docker context use rootless >/dev/null 2>&1
}

c_docker_rootless_check () {
	local warnings=$WARNINGS
	if ! pacman -Q docker-rootless-extras >/dev/null 2>&1; then
		warn "not set up (dotfiles init --only docker_rootless)"
		return 0
	fi
	if systemctl is-enabled --quiet docker.socket 2>/dev/null || systemctl is-active --quiet docker.service 2>/dev/null; then
		warn "the root Docker daemon is on (dotfiles init --only docker_rootless)"
	fi
	if ! DOCKER_HOST="unix://$DOCKER_ROOTLESS_SOCK" docker info --format '{{.SecurityOptions}}' 2>/dev/null | grep -q 'name=rootless'; then
		warn "the rootless daemon does not answer (systemctl --user status docker)"
	elif ! docker info --format '{{.SecurityOptions}}' 2>/dev/null | grep -q 'name=rootless'; then
		warn "docker does not use the rootless daemon here (docker context use rootless, DOCKER_HOST)"
	fi
	if [ "$(loginctl show-user "$(id -un)" -p Linger --value 2>/dev/null)" != yes ]; then
		warn "linger is off: the daemon stops when you log out (loginctl enable-linger)"
	fi
	[ "$WARNINGS" -gt "$warnings" ] || ok "running as your user"
}
