# Agent notes

Read README.md first. Rules that are easy to get wrong:

- Edit files in the repo layers (`common/`, `non-omarchy/`, `macos/`, `omarchy/`, `debian/`, `hosts/<name>/`), never the linked copies in `~`. A file lives in exactly one layer.
- A new config file: `dotfiles adopt <file> [layer]`, or add it to a layer and run `dotfiles link`. Don't call `stow` directly; `dotfiles link` prepares directories and backs up files in the way first.
- `common/.aliases`, `.functions`, `.exports` are sourced by zsh (macOS) and bash (Omarchy, servers): no zsh-only syntax.
- Everything in `dotfiles` and `lib/` must run on macOS's `/bin/bash` 3.2: no associative arrays, `mapfile`, `${var,,}` or `readlink -f`.
- New tool to install or update: a component in `lib/components/<name>.sh` plus its name in `COMPONENT_ORDER` (`lib/core.sh`). A plain package: `dotfiles package add <name>`.
- On Omarchy, never run `pacman -Syu` or edit `/usr/share/omarchy`; updates go through `omarchy update`, overrides into `~/.config`.
- Test with `tests/run` (Docker). Add assertions to `tests/containers/*.sh` for new behavior.
