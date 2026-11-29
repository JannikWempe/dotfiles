#!/bin/bash

# Install herdr plugins. Safe to rerun.
# Needs a running, version-matching herdr server (plugin cmds talk to it).
# Plugin configs (common/.config/herdr/plugins/config/*) are linked by ./dotfiles link.

PROMPT='[herdr]'

herdr plugin install thanhdat77/herdr-navigator --yes
herdr plugin install JanTvrdik/herdr-command-palette --yes
herdr plugin install devashish2203/herdr-worktrunk --yes

echo "$PROMPT Done"
