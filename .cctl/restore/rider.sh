#!/usr/bin/env bash
set -euo pipefail

# Recognize standalone JetBrains distributions before offering the AUR package.
for dir in "$HOME"/Desktop/rider* "$HOME"/Applications/Rider*; do
    if [[ -x $dir/bin/rider && -f $dir/product-info.json ]] &&
       grep -Eq '"productCode"[[:space:]]*:[[:space:]]*"RD"' "$dir/product-info.json"; then
        restore_record directory local "$dir"
        exit 0
    fi
done
restore_aur rider
