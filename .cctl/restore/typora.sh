#!/usr/bin/env bash
set -euo pipefail

if pacman -Q -- typora >/dev/null 2>&1; then
    restore_record pacman aur typora
else
    restore_aur typora-free
fi
