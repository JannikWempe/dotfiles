#!/bin/bash

# Set up a Mac: Homebrew + Brewfile, oh-my-zsh, dotfile links, mise tools.
# Safe to rerun. System defaults are separate: ./setup/macos-defaults.sh

set -e

PROMPT='[macos-setup]'
DOTFILES="$(cd "$(dirname "$0")/.." && pwd -P)"

# ---------------------------------------------
# Homebrew
# ---------------------------------------------

if ! command -v brew &>/dev/null; then
	echo "$PROMPT Installing Homebrew"
	/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
	eval "$(/opt/homebrew/bin/brew shellenv)"
fi

brew update
brew upgrade
brew bundle --file="$DOTFILES/packages/Brewfile"

# ---------------------------------------------
# zsh: oh-my-zsh + plugins (zsh is already the macOS default shell)
# ---------------------------------------------

if [ ! -d ~/.oh-my-zsh ]; then
	RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
fi
ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
clone_if_missing () {
	[ -d "$2/.git" ] || git clone --depth=1 "$1" "$2"
}
clone_if_missing https://github.com/romkatv/powerlevel10k.git "$ZSH_CUSTOM/themes/powerlevel10k"
clone_if_missing https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
clone_if_missing https://github.com/zsh-users/zsh-completions.git "$ZSH_CUSTOM/plugins/zsh-completions"
# Sourced by .exports
clone_if_missing https://github.com/junegunn/fzf-git.sh.git ~/fzf-git.sh

# ---------------------------------------------
# Dotfiles
# ---------------------------------------------

"$DOTFILES/dotfiles" link

# tmux plugin manager + plugins from tmux.conf
TPM=~/.config/tmux/plugins/tpm
[ -f "$TPM/tpm" ] || git clone --depth=1 https://github.com/tmux-plugins/tpm "$TPM"
"$TPM/bin/install_plugins" || echo "$PROMPT tmux plugin install failed, press prefix + I inside tmux instead"

# Languages (node, rust, go, ...) via mise — see common/.config/mise/config.toml
mise install

brew cleanup

echo "$PROMPT Done. For macOS system defaults run ./setup/macos-defaults.sh"
