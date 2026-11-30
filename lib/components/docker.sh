# shellcheck shell=bash
# Docker Engine from Docker's apt repo (servers; Omarchy ships docker itself,
# macOS uses Docker Desktop/OrbStack).
# https://docs.docker.com/engine/install/ubuntu/
# https://docs.docker.com/engine/install/linux-postinstall/
component docker "debian" optional "Docker"

c_docker_install () {
	local id codename conflicting
	if ! has docker || ! docker compose version >/dev/null 2>&1; then
		id="$(os_release ID)"
		codename="$(os_release UBUNTU_CODENAME)"
		codename="${codename:-$(os_release VERSION_CODENAME)}"

		# Unofficial distro packages conflict with Docker's own
		conflicting="$(dpkg --get-selections docker.io docker-compose docker-compose-v2 docker-doc docker-buildx podman-docker containerd runc 2>/dev/null | awk '$2 == "install" { print $1 }')"
		if [ -n "$conflicting" ]; then
			# shellcheck disable=SC2086
			as_root apt-get remove -y $conflicting || return 1
		fi

		as_root install -m 0755 -d /etc/apt/keyrings &&
			curl -fsSL "https://download.docker.com/linux/$id/gpg" | as_root tee /etc/apt/keyrings/docker.asc >/dev/null &&
			as_root chmod a+r /etc/apt/keyrings/docker.asc || return 1
		as_root rm -f /etc/apt/sources.list.d/docker.list # one-line format of older versions
		as_root tee /etc/apt/sources.list.d/docker.sources >/dev/null <<SOURCES || return 1
Types: deb
URIs: https://download.docker.com/linux/$id
Suites: $codename
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
SOURCES

		# Written before the install so the daemon starts with it; never overwrites local edits.
		# - "local" log driver rotates logs (default json-file grows unbounded)
		# - Published ports bind to localhost unless an address is given explicitly
		#   (-p 0.0.0.0:80:80), because Docker's port publishing bypasses ufw
		if [ ! -f /etc/docker/daemon.json ]; then
			as_root mkdir -p /etc/docker
			as_root tee /etc/docker/daemon.json >/dev/null <<'JSON'
{
  "log-driver": "local",
  "ip": "127.0.0.1",
  "default-network-opts": {
    "bridge": {
      "com.docker.network.bridge.host_binding_ipv4": "127.0.0.1"
    }
  }
}
JSON
		fi

		as_root apt-get update -qq &&
			as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin &&
			as_root systemctl enable --now docker.service containerd.service || return 1
	fi

	# Docker group = root-equivalent access, takes effect after re-login
	as_root groupadd -f docker && as_root usermod -aG docker "$(id -un)"
}

# Docker updates come with the system packages (apt upgrade).
c_docker_update () {
	return 0
}

c_docker_check () {
	if ! has docker; then
		warn "docker is not installed (dotfiles init --only docker)"
	elif id -nG | tr ' ' '\n' | grep -qx docker; then
		ok "installed, you are in the docker group"
	else
		warn "you are not in the docker group yet (log out and back in)"
	fi
}
