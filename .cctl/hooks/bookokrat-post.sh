#!/usr/bin/env bash
set -euo pipefail

desktop-file-validate "$3"
update-desktop-database "$(dirname -- "$3")"
