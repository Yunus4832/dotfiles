#!/usr/bin/env bash
set -euo pipefail

checkout=$(mktemp -d)
trap 'rm -rf -- "$checkout"' EXIT
git clone --depth=1 --single-branch -- https://gitee.com/Yunus0712/vim-config.git "$checkout"
cd -- "$checkout"
./deploy.sh
