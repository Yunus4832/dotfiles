#!/usr/bin/env bash
set -euo pipefail

checkout=$(mktemp -d)
trap 'rm -rf -- "$checkout"' EXIT

git clone --depth=1 --single-branch --branch main -- https://github.com/Yunus4832/LanTransfer.git "$checkout"
"$checkout/linux/install.sh"
