#!/usr/bin/env bash
set -euo pipefail

themes_source=.local/share/fcitx5/themes
themes_target=$HOME/.local/share/fcitx5/themes

mkdir -p -- "$themes_target"
cp -a -- "$themes_source/." "$themes_target/"
