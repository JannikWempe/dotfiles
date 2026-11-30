# shellcheck shell=bash
# Coding agents from packages/omarchy-agents.txt. Omarchy 4.6+ ships each as a
# package that `omarchy update` keeps current (Pi comes preinstalled);
# omarchy-install-ai-cli also sets up account switching, herdr hooks and a
# launcher. On Omarchy 4.5 the agents are mise tools that install themselves on
# first run. macOS gets its agents from the Brewfile.
component agents "omarchy" optional "Coding agents"

agent_list () {
	read_list "$DOTFILES/packages/omarchy-agents.txt"
}

c_agents_install () {
	local agent status=0
	if ! has omarchy-install-ai-cli; then
		ok "Omarchy 4.5: agents install themselves on first run"
		return 0
	fi
	for agent in $(agent_list); do
		omarchy-install-ai-cli "$agent" || { warn "installing $agent failed"; status=1; }
	done
	return $status
}

c_agents_check () {
	local agent
	for agent in pi $(agent_list); do
		if has "$agent"; then ok "$agent"; else warn "$agent is not installed (dotfiles init --only agents)"; fi
	done
}
