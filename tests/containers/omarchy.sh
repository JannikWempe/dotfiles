#!/bin/bash
# Fake Omarchy on Arch: Omarchy's package files in /usr/share/omarchy, its user
# defaults in /etc/skel, its real pkg/hook helpers, and stubs for what needs
# Omarchy's own repo (omarchy-update, omarchy-install-ai-cli).
# docker_rootless is skipped: it needs yay, a systemd user session and linger.
# Mounts: /src = this repo, /omarchy = an Omarchy checkout.

. /src/tests/containers/lib.sh

step "setup"
sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf # docker's seccomp breaks pacman's sandbox
pacman -Syu --noconfirm --needed git sudo bash-completion diffutils >/dev/null 2>&1 || { echo "pacman failed"; exit 1; }

cp -a /omarchy /usr/share/omarchy
mkdir -p /etc/skel/.config
cp -a /omarchy/config/. /etc/skel/.config/
cp /omarchy/default/bashrc /etc/skel/.bashrc
mkdir -p /etc/skel/.config/nvim && echo '-- omarchy-nvim' >/etc/skel/.config/nvim/init.lua
for cmd in omarchy-pkg-add omarchy-pkg-missing omarchy-pkg-present omarchy-cmd-present omarchy-hook; do
	ln -s "/usr/share/omarchy/bin/$cmd" "/usr/local/bin/$cmd"
done
cat >/usr/local/bin/omarchy-update <<'STUB'
#!/bin/bash
echo "omarchy-update $*" >>/tmp/calls
omarchy-hook post-update
STUB
chmod +x /usr/local/bin/omarchy-update
# Omarchy 4.6+ installs agents as packages; 4.5 has no such command.
if [ -f /omarchy/bin/omarchy-install-ai-cli ]; then
	cat >/usr/local/bin/omarchy-install-ai-cli <<'STUB'
#!/bin/bash
echo "omarchy-install-ai-cli $*" >>/tmp/calls
STUB
	chmod +x /usr/local/bin/omarchy-install-ai-cli
fi
touch /tmp/calls && chmod 666 /tmp/calls

useradd -m u
echo 'u ALL=(ALL) NOPASSWD: ALL' >/etc/sudoers.d/u
copy_repo
# A short package list keeps the test fast; the mechanism is the same.
printf 'stow\ntmux\njq\n' >/home/u/dotfiles/packages/omarchy.txt
su - u -c 'cd ~/dotfiles && git commit -qam "test package list"'
H="$(su - u -c 'uname -n | cut -d. -f1')"

step "init"
expect_ok './dotfiles init --skip mise,tmux_plugins,docker_rootless' "init succeeds"
expect_true 'pacman -Q stow tmux jq >/dev/null' "packages installed through omarchy-pkg-add"
if [ -f /omarchy/bin/omarchy-install-ai-cli ]; then
	expect_true 'grep -q "omarchy-install-ai-cli claude" /tmp/calls && grep -q "omarchy-install-ai-cli opencode" /tmp/calls' "agents installed through omarchy-install-ai-cli"
else
	expect_out 'Omarchy 4.5: agents install themselves' "Omarchy 4.5: agents left to mise"
fi
expect_link .bashrc omarchy/.bashrc
expect_link .aliases common/.aliases
expect_link .config/git/config common/.config/git/config
expect_link .config/git/platform.gitconfig omarchy/.config/git/platform.gitconfig
expect_link .config/lazygit/config.yml common/.config/lazygit/config.yml
expect_true '[ -f /home/u/.config/tmux/tmux.conf ] && [ ! -L /home/u/.config/tmux/tmux.conf ]' "Omarchy's own tmux.conf untouched"
expect_true '[ ! -L /home/u/.config/btop/btop.conf ]' "btop.conf not linked on Omarchy"
expect_link .config/omarchy/hooks/post-update.d/dotfiles-check omarchy/.config/omarchy/hooks/post-update.d/dotfiles-check
expect_link .config/uwsm/env.d/20-docker-rootless omarchy/.config/uwsm/env.d/20-docker-rootless
expect_link .config/nvim common/.config/nvim
expect_true '[ "$(readlink /home/u/.config/nvim/lua/plugins/theme.lua)" = /home/u/.local/state/omarchy/current/theme/neovim.lua ]' "nvim theme.lua links to the Omarchy theme"
expect_link .local/bin/dotfiles dotfiles
expect_real_dir .config/tmux
expect_real_dir .config/hypr
expect_real_dir .config/omarchy/hooks/post-update.d
expect_true 'ls /home/u/.bashrc.bak.* /home/u/.config/git/config.bak.* /home/u/.config/nvim.bak.*/init.lua >/dev/null' "Omarchy's files backed up"
expect_true '[ -f /home/u/.gitconfig ] && [ ! -L /home/u/.gitconfig ]' "~/.gitconfig is machine-local"
expect_true '[ -f /home/u/fzf-git.sh/fzf-git.sh ]' "fzf-git cloned"
expect_true '[ -f /home/u/.config/hypr/hyprland.lua ] && [ ! -L /home/u/.config/hypr/hyprland.lua ]' "Omarchy's own hypr files untouched"

step "init again is a no-op"
# shellcheck disable=SC2034 # used in expect_true
backups="$(find /home/u -name '*.bak.*' | wc -l)"
expect_ok './dotfiles init --skip mise,tmux_plugins,docker_rootless' "second init succeeds"
expect_true '[ "$(find /home/u -name "*.bak.*" | wc -l)" = "$backups" ]' "no new backups"

step "shells"
expect_ok 'bash -ic "echo OMARCHY_PATH=\$OMARCHY_PATH; command -v dotfiles; alias up c; git config credential.https://github.com.helper | tail -1"' "interactive bash"
expect_out 'OMARCHY_PATH=/usr/share/omarchy' "Omarchy environment loaded"
expect_out '/home/u/.local/bin/dotfiles' "dotfiles on PATH"
expect_out "up='dotfiles update'" "up runs dotfiles update"
expect_out "c='clear'" "own aliases override Omarchy's"
expect_out 'gh auth git-credential' "git credentials through gh"
expect_ok 'bash -c "source ~/.bashrc; type up 2>&1 | head -1"' "non-interactive bash (agents)"
expect_out 'not found' "non-interactive shells skip aliases"

step "doctor"
expect_ok './dotfiles doctor' "doctor passes"
expect_out 'every file of common omarchy' "all links fine"

step "an update's migration replaces a link (sed -i)"
su - u -c 'sed -i "s/^disableStartupPopups: true$/disableStartupPopups: true # migrated/" ~/.config/lazygit/config.yml'
expect_fail './dotfiles doctor' "doctor fails"
expect_out 'replaced by a regular file' "doctor names the file"
expect_out '+disableStartupPopups: true # migrated' "doctor shows the diff"
expect_ok 'omarchy-hook post-update' "post-update hook runs"
expect_out 'Check dotfiles' "hook ran dotfiles"
expect_out 'replaced by a regular file' "hook reports it"
expect_ok './dotfiles adopt ~/.config/lazygit/config.yml && git diff --stat' "adopt the migrated version"
expect_out 'config.yml *| *2 +-' "change is in the repo"
expect_link .config/lazygit/config.yml common/.config/lazygit/config.yml
expect_ok './dotfiles doctor --only stow' "links fine again"
su - u -c 'cd ~/dotfiles && git commit -qam adopt'

step "Omarchy changes a default you override"
echo '# new default' >>/etc/skel/.bashrc
expect_ok './dotfiles doctor' "doctor still passes (optional)"
expect_out 'Omarchy changed its default for ~/.bashrc' "reports the change"
expect_out '+# new default' "shows the diff"
expect_ok './dotfiles ack && ./dotfiles doctor --only omarchy_defaults' "ack"
expect_out 'no Omarchy default changed' "reviewed"

step "adopt Omarchy overrides into the platform and host layer"
su - u -c 'echo "-- mine" >>~/.config/hypr/bindings.lua; echo "-- this machine" >>~/.config/hypr/monitors.lua'
expect_ok './dotfiles adopt ~/.config/hypr/bindings.lua' "adopt into omarchy/"
expect_ok "./dotfiles adopt ~/.config/hypr/monitors.lua hosts/$H" "adopt into hosts/$H"
expect_link .config/hypr/bindings.lua omarchy/.config/hypr/bindings.lua
expect_link .config/hypr/monitors.lua "hosts/$H/.config/hypr/monitors.lua"
expect_ok './dotfiles layers' "layers"
expect_out "hosts/$H" "host layer active"
expect_ok './dotfiles link && ./dotfiles doctor --only stow' "relink keeps everything"
su - u -c 'cd ~/dotfiles && git add -A && git commit -qm hypr'

step "a file in two layers"
su - u -c 'cp ~/dotfiles/omarchy/.config/hypr/bindings.lua ~/dotfiles/common/.config/hypr/bindings.lua 2>/dev/null || (mkdir -p ~/dotfiles/common/.config/hypr && cp ~/dotfiles/omarchy/.config/hypr/bindings.lua ~/dotfiles/common/.config/hypr/)'
su - u -c 'rm ~/.config/lazygit/config.yml && echo "# from Omarchy" >~/.config/lazygit/config.yml'
# shellcheck disable=SC2034 # used in expect_true
backups="$(find /home/u -name '*.bak.*' | wc -l)"
expect_fail './dotfiles link' "link refuses"
expect_true '[ ! -L /home/u/.config/lazygit/config.yml ] && [ "$(cat /home/u/.config/lazygit/config.yml)" = "# from Omarchy" ]' "a file moved aside is put back"
expect_true '[ "$(find /home/u -name "*.bak.*" | wc -l)" = "$backups" ]' "no backups left behind"
expect_link .config/hypr/bindings.lua omarchy/.config/hypr/bindings.lua
expect_fail './dotfiles doctor --only stow' "doctor fails"
expect_out 'more than one layer' "doctor names the problem"
su - u -c 'rm -r ~/dotfiles/common/.config/hypr'
su - u -c 'rm ~/.config/lazygit/config.yml'

step "a file removed from the repo"
su - u -c 'cd ~/dotfiles && git rm -q common/.config/lazygit/config.yml && git commit -qm rm'
expect_ok './dotfiles link' "link"
expect_true '[ ! -e /home/u/.config/lazygit/config.yml ] && [ ! -L /home/u/.config/lazygit/config.yml ]' "stale link removed"

step "packages"
expect_ok './dotfiles package add tree' "package add"
expect_true 'pacman -Q tree >/dev/null && grep -qx tree /home/u/dotfiles/packages/omarchy.txt' "installed and listed"
expect_ok './dotfiles package remove tree' "package remove"
expect_true '! grep -qx tree /home/u/dotfiles/packages/omarchy.txt' "unlisted"
su - u -c 'cd ~/dotfiles && git checkout -q packages/omarchy.txt'

step "update"
: >/tmp/calls
expect_ok './dotfiles update --skip mise,tmux_plugins,docker_rootless' "update succeeds"
expect_true 'grep -q "^omarchy-update" /tmp/calls' "packages updated through omarchy update"
expect_out 'no upstream branch' "no pull without upstream"
if printf '%s' "$OUT" | grep -q 'Check dotfiles'; then nope "hook skipped inside dotfiles update"; else pass "hook skipped inside dotfiles update"; fi

step "dry run"
su - u -c 'echo x >~/.inputrc'
expect_ok 'touch common/.inputrc && ./dotfiles init --dry-run' "dry run"
expect_out 'would run c_packages_install_omarchy' "shows the plan"
expect_out 'would: mv /home/u/.inputrc' "shows the backup"
expect_out 'would: stow -R' "shows the stow call"
expect_true '[ ! -L /home/u/.inputrc ] && [ -z "$(find /home/u -maxdepth 1 -name ".inputrc.bak.*")" ]' "changes nothing"
su - u -c 'rm ~/dotfiles/common/.inputrc'

step "components"
expect_ok './dotfiles components' "components"
expect_out 'agents' "lists components"

finish
