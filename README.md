# dotfiles

My dotfiles for macOS (zsh), [Omarchy](https://omarchy.org) (bash) and Debian/Ubuntu servers (bash), managed by a small CLI, `dotfiles`, and linked with [GNU Stow](https://www.gnu.org/software/stow/).

## Quick start

```sh
git clone <this repo> ~/Code/Private/dotfiles
~/Code/Private/dotfiles/dotfiles init
```

After that, `dotfiles` is on PATH (`~/.local/bin/dotfiles`).

## Layout

```
dotfiles          the CLI (entry point)
lib/              core.sh (platform, components), layers.sh (stow), packages.sh
lib/components/   one file per component
common/           layer for every machine: shell aliases/functions/exports, git, nvim, lazygit, yazi, herdr plugin configs, mise
non-omarchy/      layer for every machine except Omarchy, which ships its own integrated version: tmux, btop, herdr
macos/            layer: .zshrc + p10k, ghostty, karabiner, git keychain + signing
omarchy/          layer: .bashrc, Omarchy overrides (~/.config/hypr/*.lua, ...), post-update hook
debian/           layer: .bashrc for servers, git credentials
hosts/<hostname>/ layer for one machine only, e.g. hosts/framework/.config/hypr/monitors.lua
packages/         Brewfile, omarchy.txt, omarchy-agents.txt, debian.txt
scripts/          macos-defaults.sh
templates/        project config templates (javascript, python), not linked
tests/            tests/run: shellcheck + Docker tests (Omarchy, Debian, bash 3.2)
```

Shell files shared by zsh and bash (`.aliases`, `.functions`, `.exports`) must stay free of zsh-only syntax.

## The CLI

| Command | What it does |
|---|---|
| `dotfiles init` | Set up the machine: every component's install step. Safe to rerun. |
| `dotfiles update` (`up`) | `git pull`, then every component's update step |
| `dotfiles doctor` | Check every component; exits 1 when a required one fails |
| `dotfiles link` | Link the layers (= `init --only stow`) |
| `dotfiles adopt <file> [layer]` | Move a live file into the repo and link it |
| `dotfiles ack` | Mark changed Omarchy defaults as reviewed |
| `dotfiles package add\|remove\|list` | Install a package and add it to this platform's list |
| `dotfiles components` / `layers` | What runs here, which layers are linked |

`init`, `update` and `doctor` take `--only a,b` and `--skip a,b`; `init` and `update` take `--dry-run`.

### Components

The platform is detected once: `macos`, `omarchy` (`/usr/share/omarchy` exists) or `debian`. Each component in `lib/components/<name>.sh` declares the platforms it runs on and a mode, and defines `c_<name>_install`, `_update` and `_check` steps. A step can differ per platform: `c_packages_install_omarchy` wins over `c_packages_install`. `init`, `update` and `doctor` walk the same list (`COMPONENT_ORDER` in `lib/core.sh`), so nothing gets installed and then forgotten.

Modes: `required` (failure stops init/update, fails doctor), `optional` (warns and continues), `optin` (only with `--only`, e.g. `dotfiles init --only macos_defaults`, `--only harden`, `--only herdr`).

Updates go through each system's own updater: `brew upgrade` on macOS, `omarchy update` on Omarchy (snapshots, migrations, coding agents, mise tools; never `pacman -Syu` there), `apt upgrade` on servers.

### Links

A machine links `common`, `non-omarchy` (except on Omarchy), its platform layer, and `hosts/<hostname>` if it exists. A file lives in exactly one layer; stow refuses overlaps.

Every directory in a layer is created as a real directory in `$HOME` before stow runs, so stow links file by file and app runtime files (tmux plugins, lazygit state, Omarchy's files next to yours in `~/.config/hypr`) never land in the repo. Only `.config/nvim`, `.config/yazi` and `.config/karabiner` are linked as whole directories (Karabiner replaces a linked `karabiner.json` on save). Files in the way are kept as `<name>.bak.<timestamp>`, links into the repo from older layouts are removed.

## Omarchy

Omarchy owns `/usr/share/omarchy` (updated by pacman) and seeds `~/.config` once from `/etc/skel`. Its user configs only hold overrides on top of the package defaults (e.g. `~/.config/hypr/hyprland.lua` loads Omarchy's defaults, then `bindings.lua`, `input.lua`, `looknfeel.lua`, ...). So:

- Only track override files you actually changed, and keep them small; Omarchy's improvements to the defaults then arrive with `omarchy update`. Track one with `dotfiles adopt ~/.config/hypr/bindings.lua` (all Omarchy machines) or `dotfiles adopt ~/.config/hypr/monitors.lua hosts/<hostname>` (this machine).
- Update with `up` (`dotfiles update`, which runs `omarchy update`). Add packages with `dotfiles package add`, coding agents to `packages/omarchy-agents.txt`.
- Migrations in `omarchy update` sometimes edit files in `~/.config`; a `sed -i` replaces a link with a regular file. The post-update hook runs `dotfiles doctor`, which reports that with a diff, and also diffs Omarchy's new `/etc/skel` defaults for every file overridden here (e.g. `.bashrc`). Resolve with `dotfiles adopt <file>` (keep the update's version) or `rm <file> && dotfiles link` (keep the repo's), then `dotfiles ack`.
- Neovim follows the Omarchy theme like Omarchy's own nvim config: the `nvim_theme` component links `~/.config/nvim/lua/plugins/theme.lua` (gitignored) to the current theme's `neovim.lua`, and `lua/config/omarchy.lua` turns the theme plugins and transparency on only on Omarchy. Elsewhere nvim keeps LazyVim's default colorscheme.
- Docker runs rootless (`docker_rootless` component): the daemon is a systemd user service, so Docker access is not root, and the root daemon is off. Same `docker`, compose and buildx commands. `DOCKER_HOST` comes from `~/.config/uwsm/env.d/20-docker-rootless` (desktop session), the `rootless` docker context covers ssh and cron, and linger keeps it running without a login. Containers can't bind ports below 1024 or use cpuset/io limits.
- mise: the shared tools are `~/.config/mise/conf.d/dotfiles.toml`; `~/.config/mise/config.toml` is machine-local, so Omarchy's Install > Development (`mise use --global`) never writes into the repo, and wins over the shared file.
- `omarchy refresh config <file>` and `omarchy reinstall configs` write through the links into the repo; review with `git diff`.

## Git

`~/.config/git/config` (common) holds the shared config and includes `~/.config/git/platform.gitconfig` (credential helper, signing). `~/.gitconfig` is machine-local and untracked, so `git config --global` writes (e.g. `safe.directory`) never land in the repo.

## Development

```sh
tests/run            # shellcheck + all container tests (needs Docker)
tests/run omarchy    # fake Omarchy on Arch; OMARCHY_REF=v4.5.0 for another release
```

## Inspirations

- [dmmulroy/.dotfiles](https://github.com/dmmulroy/.dotfiles) _(the `dot` CLI's component model)_
- [mathiasbynens/dotfiles](https://github.com/mathiasbynens/dotfiles)
- [ajmalsiddiqui/dotfiles](https://github.com/ajmalsiddiqui/dotfiles) _(initial inspiration)_
- [natelandau's ist](https://gist.github.com/natelandau/10654137)
- [kdeldycke/dotfiles](https://github.com/kdeldycke/dotfiles) _(additional macOS settings)_
- [keith/dotfiles](https://github.com/keith/dotfiles)
