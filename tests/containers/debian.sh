#!/bin/bash
# Debian server: real apt installs, migration from the old flat layout.

. /src/tests/containers/lib.sh

step "setup"
apt-get update -qq >/dev/null && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq sudo git >/dev/null 2>&1 || { echo "apt failed"; exit 1; }
useradd -m -s /bin/sh u
echo 'u ALL=(ALL) NOPASSWD: ALL' >/etc/sudoers.d/u
copy_repo
# Links of the old flat layout: files at the repo root, whole ~/.config dirs
su - u -c 'mkdir -p ~/.config ~/dotfiles/.config/tmux/plugins
ln -s ~/dotfiles/.aliases ~/.aliases
ln -s ~/dotfiles/.zshrc ~/.zshrc
ln -s ~/dotfiles/.gitconfig ~/.gitconfig
ln -s ~/dotfiles/.config/tmux ~/.config/tmux'

step "init"
expect_ok './dotfiles init --skip docker,mise,tmux_plugins' "init succeeds"
expect_out 'removing stale link .zshrc' "old links pruned"
expect_out 'replacing old directory link .config/tmux' "old directory link replaced"
expect_true '[ ! -L /home/u/.zshrc ] && [ ! -e /home/u/.zshrc ]' "~/.zshrc gone"
expect_link .bashrc debian/.bashrc
expect_link .aliases common/.aliases
expect_link .config/git/platform.gitconfig debian/.config/git/platform.gitconfig
expect_link .config/tmux/tmux.conf non-omarchy/.config/tmux/tmux.conf
expect_link .config/btop/btop.conf non-omarchy/.config/btop/btop.conf
expect_real_dir .config/tmux
expect_true '[ -f /home/u/.gitconfig ] && [ ! -L /home/u/.gitconfig ]' "~/.gitconfig is machine-local"
expect_true '[ "$(getent passwd u | cut -d: -f7)" = /usr/bin/bash ] || [ "$(getent passwd u | cut -d: -f7)" = /bin/bash ]' "login shell is bash"
expect_true 'command -v fd >/dev/null && command -v bat >/dev/null && command -v stow >/dev/null' "fd, bat, stow installed"

step "shell"
expect_ok 'bash -ic "alias up; type cd | head -1; command -v dotfiles; git config credential.https://github.com.helper | tail -1"' "interactive bash"
expect_out "up='dotfiles update'" "up alias"
expect_out 'cd is a function' "zoxide as cd"
expect_out '/home/u/.local/bin/dotfiles' "dotfiles on PATH"
expect_out 'gh auth git-credential' "git credentials through gh"

step "doctor"
expect_ok './dotfiles doctor' "doctor passes"
expect_out 'login shell is bash' "shell check"

step "update dry run"
expect_ok './dotfiles update --dry-run' "update dry run"
expect_out 'would run c_packages_update_debian' "plans apt upgrade"
expect_out 'would run c_mise_update' "plans mise upgrade"

finish
