# shellcheck shell=bash
# Server hardening: ufw (ssh only), fail2ban, unattended-upgrades. Opt-in:
# dotfiles init --only harden
component harden "debian" optin "Server hardening"

c_harden_install () {
	local ssh_ports port
	as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y ufw fail2ban unattended-upgrades || return 1

	# Allow whatever port(s) sshd actually listens on, so we don't lock ourselves out
	ssh_ports="$(as_root sshd -T 2>/dev/null | awk '$1 == "port" { print $2 }')"
	for port in ${ssh_ports:-22}; do
		as_root ufw allow "$port/tcp" comment 'ssh' || return 1
	done
	as_root ufw --force enable || return 1

	# Package defaults enable the sshd jail
	as_root systemctl enable --now fail2ban || return 1

	echo 'unattended-upgrades unattended-upgrades/enable_auto_updates boolean true' | as_root debconf-set-selections &&
		as_root dpkg-reconfigure -f noninteractive unattended-upgrades
}

c_harden_check () {
	as_root ufw status 2>/dev/null | grep -q 'Status: active' && ok "ufw is active" || warn "ufw is not active"
	systemctl is-active --quiet fail2ban && ok "fail2ban is running" || warn "fail2ban is not running"
}
