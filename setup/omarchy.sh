#!/bin/bash

# Set up an Omarchy machine on top of a fresh Omarchy install. Safe to rerun.
#
#   ./setup/omarchy.sh
#
# Keeps Omarchy in charge of the system: packages go through omarchy-pkg-add,
# updates through `omarchy update`, and only override files are linked.

set -euo pipefail

PROMPT='[omarchy-setup]'
DOTFILES="$(cd "$(dirname "$0")/.." && pwd -P)"

if [[ ! -d /usr/share/omarchy ]]; then
  echo "$PROMPT This is not an Omarchy system"
  exit 1
fi

if (( EUID == 0 )); then
  echo "$PROMPT Run as your user, not root (sudo is asked for when needed)"
  exit 1
fi

# ---------------------------------------------
# Packages
# ---------------------------------------------

echo "$PROMPT Installing packages from packages/omarchy.txt"
mapfile -t packages < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$DOTFILES/packages/omarchy.txt")
omarchy-pkg-add "${packages[@]}"

# ---------------------------------------------
# Coding agents
# ---------------------------------------------

# Omarchy 4.6+ ships every coding agent as a package from its own repo, kept
# current by `omarchy update` (Pi is preinstalled). omarchy-install-ai-cli also
# sets up the account switcher, herdr hooks and a launcher, so use it instead of
# omarchy-pkg-add. Omarchy 4.5 has no such command: there the agents are mise
# tools that install themselves on first run, so nothing is needed.
AGENTS=(claude codex opencode)

if omarchy-cmd-present omarchy-install-ai-cli; then
  for agent in "${AGENTS[@]}"; do
    echo "$PROMPT Installing $agent"
    omarchy-install-ai-cli "$agent" || echo "$PROMPT Installing $agent failed, try: omarchy install ai cli $agent"
  done
fi

# ---------------------------------------------
# Dotfiles
# ---------------------------------------------

echo "$PROMPT Linking dotfiles (Omarchy's versions are kept as *.bak.<timestamp>)"
"$DOTFILES/dotfiles" link

# Sourced by .exports
[[ -d ~/fzf-git.sh ]] || git clone --depth=1 https://github.com/junegunn/fzf-git.sh.git ~/fzf-git.sh

# tmux plugin manager + plugins from tmux.conf
tpm=~/.config/tmux/plugins/tpm
[[ -f $tpm/tpm ]] || git clone --depth=1 https://github.com/tmux-plugins/tpm "$tpm"
"$tpm/bin/install_plugins" || echo "$PROMPT tmux plugin install failed, press prefix + I inside tmux instead"

# ---------------------------------------------
# Languages via mise (~/.config/mise/config.toml)
# ---------------------------------------------

echo "$PROMPT Installing mise tools"
mise install --yes

cat <<EOF

$PROMPT Done. Remaining manual steps:
  - Open a new terminal (bash picks up the linked ~/.bashrc)
  - gh auth login            (git uses gh for GitHub credentials)
  - ./setup/herdr.sh         (inside a running herdr, installs its plugins)
  - Open nvim once to let LazyVim install its plugins
  - Tweak Omarchy via ~/.config/hypr/*.lua etc., then track a file with
      ./dotfiles adopt ~/.config/hypr/bindings.lua                 (all Omarchy machines)
      ./dotfiles adopt ~/.config/hypr/monitors.lua hosts/$(uname -n | cut -d. -f1)   (this machine only)
EOF
