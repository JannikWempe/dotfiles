#!/usr/bin/env bash

# Set up a Debian/Ubuntu (server) machine with my tools and dotfiles.
# Run with sudo from the cloned repo: user-level bits (mise, links, docker
# group) go to the invoking user. Shell: bash (dotfiles/linux/.bashrc).
#
#   sudo ./setup/debian.sh            # tools, docker, shell, dotfiles
#   sudo ./setup/debian.sh --harden   # + ufw, fail2ban, unattended-upgrades
#
# Idempotent: if a step fails, fix it and simply rerun.

set -e

PROMPT='[linux-setup]'

if [ "$(id -u)" -ne 0 ]; then
	echo "$PROMPT Run me with sudo/as root"
	exit 1
fi

HARDEN=false
case "$1" in
	--harden) HARDEN=true ;;
	'') ;;
	*) echo "$PROMPT Unknown option '$1'. Usage: sudo $0 [--harden]"; exit 1 ;;
esac

DOTFILES="$(cd "$(dirname "$0")/.." && pwd -P)"

# Real user for user-level installs when run via sudo
TARGET_USER="${SUDO_USER:-root}"
TARGET_HOME=$(eval echo "~$TARGET_USER")
MISE="$TARGET_HOME/.local/bin/mise"

as_user () {
	sudo -u "$TARGET_USER" -H "$@"
}

clone_if_missing () {
	[ -d "$2/.git" ] || as_user git clone --depth=1 "$1" "$2"
}

# Gives $ID (debian|ubuntu) and $VERSION_CODENAME, used for the Docker repo
. /etc/os-release

# No interactive dialogs (needrestart, config file prompts) during apt runs
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a

apt update -y
apt upgrade -y

# ---------------------------------------------
# Tools I use often
# ---------------------------------------------

echo "$PROMPT Installing CLI tools"

# sudo/curl also needed by the mise installer below.
# build-essential/unzip: mise builds (python, rust) and LazyVim treesitter parsers
apt install -y sudo git vim httpie tree curl ca-certificates gnupg jq \
	bash-completion tmux fzf fd-find ripgrep bat zoxide eza git-delta gh btop \
	unzip build-essential

# Debian/Ubuntu ship fd and bat under different names
ln -sfn "$(command -v fdfind)" /usr/local/bin/fd
ln -sfn "$(command -v batcat)" /usr/local/bin/bat

# ---------------------------------------------
# Docker
# https://docs.docker.com/engine/install/ubuntu/
# https://docs.docker.com/engine/install/linux-postinstall/
# ---------------------------------------------

echo "$PROMPT Installing Docker"

# Unofficial distro packages conflict with Docker's own
conflicting=$(dpkg --get-selections docker.io docker-compose docker-compose-v2 docker-doc docker-buildx podman-docker containerd runc 2>/dev/null | awk '$2 == "install" { print $1 }')
if [ -n "$conflicting" ]; then
	apt remove -y $conflicting
fi

install -m 0755 -d /etc/apt/keyrings
curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
rm -f /etc/apt/sources.list.d/docker.list # one-line format used by older versions of this script
cat > /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/$ID
Suites: ${UBUNTU_CODENAME:-$VERSION_CODENAME}
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

# Written before the install so the daemon starts with it; never overwrite local edits.
# - "local" log driver rotates logs (default json-file grows unbounded)
# - Published ports bind to localhost unless an address is given explicitly
#   (-p 0.0.0.0:80:80), because Docker's port publishing bypasses ufw
mkdir -p /etc/docker
if [ ! -f /etc/docker/daemon.json ]; then
	cat > /etc/docker/daemon.json <<'EOF'
{
  "log-driver": "local",
  "ip": "127.0.0.1",
  "default-network-opts": {
    "bridge": {
      "com.docker.network.bridge.host_binding_ipv4": "127.0.0.1"
    }
  }
}
EOF
fi

apt update -y
apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker.service containerd.service

# Docker group = root-equivalent access, takes effect after re-login
groupadd -f docker
usermod -aG docker "$TARGET_USER"
docker version

# ---------------------------------------------
# Dotfiles
# ---------------------------------------------

echo "$PROMPT Linking dotfiles"

# Layers common + linux; existing files are kept as *.bak.<timestamp>
as_user "$DOTFILES/dotfiles" link || echo "$PROMPT Linking finished with warnings, see above"

# ---------------------------------------------
# Shell: bash (dotfiles/linux/.bashrc)
# ---------------------------------------------

if [ "$(getent passwd "$TARGET_USER" | cut -d: -f7)" != "$(command -v bash)" ]; then
	chsh -s "$(command -v bash)" "$TARGET_USER"
fi

# Sourced by .exports
clone_if_missing https://github.com/junegunn/fzf-git.sh.git "$TARGET_HOME/fzf-git.sh"

# tmux plugin manager + plugins from tmux.conf (plugins dir is gitignored)
TPM="$TARGET_HOME/.config/tmux/plugins/tpm"
[ -f "$TPM/tpm" ] || as_user git clone --depth=1 https://github.com/tmux-plugins/tpm "$TPM"
as_user "$TPM/bin/install_plugins" || echo "$PROMPT tmux plugin install failed, press prefix + I inside tmux instead"

# ---------------------------------------------
# Programming Languages and Tools via mise
# ---------------------------------------------

echo "$PROMPT Installing mise tools (this may take a while)"

# Runtimes come from common/.config/mise/config.toml (shared with macOS).
# Tools that macOS gets from the Brewfile go into the gitignored, machine-local
# config.local.toml; apt's versions are too old or missing.
[ -x "$MISE" ] || as_user sh -c 'curl -fsSL https://mise.run | sh'
as_user "$MISE" use --yes --path "$TARGET_HOME/.config/mise/config.local.toml" \
	neovim@latest lazygit@latest yazi@latest tree-sitter@latest
as_user "$MISE" install --yes

# ---------------------------------------------
# Server hardening (--harden)
# ---------------------------------------------

if [ "$HARDEN" = true ]; then
	echo "$PROMPT Hardening"

	apt install -y ufw fail2ban unattended-upgrades

	# Allow whatever port(s) sshd actually listens on, so we don't lock ourselves out
	ssh_ports=$(sshd -T 2>/dev/null | awk '$1 == "port" { print $2 }')
	for port in ${ssh_ports:-22}; do
		ufw allow "$port/tcp" comment 'ssh'
	done
	ufw --force enable

	# Package defaults enable the sshd jail
	systemctl enable --now fail2ban

	echo 'unattended-upgrades unattended-upgrades/enable_auto_updates boolean true' | debconf-set-selections
	dpkg-reconfigure -f noninteractive unattended-upgrades
fi

apt clean

cat <<EOF

$PROMPT Done. Remaining manual steps:
  - Log out and back in (bash as login shell, docker group membership)
  - gh auth login (git uses gh for GitHub credentials)
  - Open nvim once to let LazyVim install its plugins
EOF
