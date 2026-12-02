#!/bin/bash
# Linking and checking under bash 3.2, macOS's /bin/bash (macOS layer).

. /src/tests/containers/lib.sh

step "setup"
apk add -q stow git >/dev/null || { echo "apk failed"; exit 1; }
ln -sf /usr/local/bin/bash /bin/bash # bash:3.2 image keeps bash in /usr/local/bin
bash --version | head -1
adduser -D -s /bin/sh u
copy_repo

step "link"
expect_ok 'DOTFILES_PLATFORM=macos ./dotfiles link' "link succeeds"
expect_link .zshrc macos/.zshrc
expect_link .gitignore_global common/.gitignore_global
expect_link .aliases common/.aliases
expect_link .config/git/platform.gitconfig macos/.config/git/platform.gitconfig
expect_link .config/nvim common/.config/nvim
expect_true '[ ! -e /home/u/.config/nvim/lua/plugins/theme.lua ] && [ ! -L /home/u/.config/nvim/lua/plugins/theme.lua ]' "no Omarchy theme link off Omarchy"
expect_link .local/bin/dotfiles dotfiles
expect_real_dir .config/tmux
expect_link .config/tmux/tmux.conf non-omarchy/.config/tmux/tmux.conf
expect_link .config/btop/btop.conf non-omarchy/.config/btop/btop.conf
expect_ok 'DOTFILES_PLATFORM=macos ./dotfiles doctor --only stow' "doctor"
expect_ok 'DOTFILES_PLATFORM=macos ./dotfiles link' "relink"

step "adopt"
su - u -c 'mkdir -p ~/.config/karabiner && echo "{}" >~/.config/karabiner/karabiner.json'
expect_ok 'DOTFILES_PLATFORM=macos ./dotfiles adopt ~/.config/karabiner/karabiner.json' "adopt"
expect_link .config/karabiner/karabiner.json macos/.config/karabiner/karabiner.json
expect_ok 'DOTFILES_PLATFORM=macos ./dotfiles components' "components"

finish
