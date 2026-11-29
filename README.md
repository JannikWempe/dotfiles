# dotfiles

My dotfiles for macOS (zsh), [Omarchy](https://omarchy.org) (bash) and Debian/Ubuntu servers (bash).

## Layout

Each layer mirrors `$HOME`. A machine links `common` plus its platform layer, plus `hosts/<hostname>` if that exists. Later layers win.

```
common/      everywhere: .aliases .functions .exports, git, nvim, tmux, lazygit, yazi, herdr, mise, btop
macos/       .zshrc + p10k, ghostty, git credential/signing
omarchy/     .bashrc, Omarchy overrides (~/.config/hypr/*.lua, ~/.config/omarchy/...), post-update hook
linux/       servers: .bashrc, git credentials
hosts/<name> machine-only files, e.g. hosts/framework/.config/hypr/monitors.lua
setup/       macos.sh, macos-defaults.sh, omarchy.sh, debian.sh, herdr.sh
packages/    Brewfile, omarchy.txt
templates/   project config templates (javascript, python), not linked
```

Shell config shared between zsh and bash (`.aliases`, `.functions`, `.exports`) must stay free of zsh-only syntax.

## Usage

```sh
git clone <this repo> ~/Code/Private/dotfiles && cd ~/Code/Private/dotfiles
./setup/omarchy.sh        # or ./setup/macos.sh, or sudo ./setup/debian.sh
```

Day to day:

```sh
./dotfiles link [--dry-run] # link the layers for this machine (rerun after adding files)
./dotfiles check            # broken links, changed Omarchy defaults, uncommitted changes
./dotfiles adopt <file> [layer]   # move a live file into the repo and link it
./dotfiles ack              # mark changed Omarchy defaults as reviewed
```

Files are linked one by one, so `~/.config/hypr`, `~/.config/tmux` etc. stay real directories and app runtime files never end up in the repo. Only `.config/nvim` and `.config/yazi` are linked as whole directories. Nothing is deleted: replaced files are kept as `<name>.bak.<timestamp>`, and stale links into the repo are removed.

## Omarchy

Omarchy owns `/usr/share/omarchy` (updated by pacman) and seeds `~/.config` once from `/etc/skel`. Its user configs only hold overrides on top of the package defaults (e.g. `~/.config/hypr/hyprland.lua` loads Omarchy's defaults, then `bindings.lua`, `input.lua`, `looknfeel.lua`, ...). So:

- Only track override files you actually changed, and keep them small; Omarchy's improvements to the defaults then arrive with `omarchy update`. Track one with `./dotfiles adopt ~/.config/hypr/bindings.lua` (all Omarchy machines) or `./dotfiles adopt ~/.config/hypr/monitors.lua hosts/<name>` (this machine).
- Update with `omarchy update` (or `up`), never `pacman -Syu`. Add packages to `packages/omarchy.txt`.
- Migrations in `omarchy update` sometimes edit files in `~/.config`; a `sed -i` replaces a symlink with a regular file. The post-update hook (`omarchy/.config/omarchy/hooks/post-update.d/dotfiles-check`) runs `./dotfiles check`, which reports that with a diff, and also diffs Omarchy's new `/etc/skel` defaults for every file overridden here (e.g. `.bashrc`). Resolve with `./dotfiles adopt <file>` (keep the update's version) or `rm <file> && ./dotfiles link` (keep the repo's), then `./dotfiles ack`.
- `omarchy refresh config <file>` and `omarchy reinstall configs` write through the links into the repo; review with `git diff`.

## Git

`~/.config/git/config` (common) holds the shared config and includes `~/.config/git/platform.gitconfig` (credential helper, signing). `~/.gitconfig` is machine-local and untracked, so `git config --global` writes (e.g. `safe.directory`) never land in the repo.

## Inspirations

- [mathiasbynens/dotfiles](https://github.com/mathiasbynens/dotfiles)
- [ajmalsiddiqui/dotfiles](https://github.com/ajmalsiddiqui/dotfiles) _(initial inspiration)_
- [natelandau's ist](https://gist.github.com/natelandau/10654137)
- [kdeldycke/dotfiles](https://github.com/kdeldycke/dotfiles) _(additional macOS settings)_
- [keith/dotfiles](https://github.com/keith/dotfiles)
