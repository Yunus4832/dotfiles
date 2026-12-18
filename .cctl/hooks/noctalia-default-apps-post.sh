#!/usr/bin/env bash
set -euo pipefail

# Noctalia prefers the local plugin with the same ID. Leave its Git cache intact.
upstream="${XDG_STATE_HOME:-$HOME/.local/state}/noctalia/plugins/materialized/community/default-apps"
data="${XDG_DATA_HOME:-$HOME/.local/share}/noctalia"
dest="$data/plugins/default-apps"
marker=.cctl-default-apps
if [[ ! -f "$upstream/plugin.toml" ]]; then
    echo "cctl: Default Apps not installed here, skipping its patch" >&2
    exit 0
fi
if [[ -L $dest || ( -e $dest && ! -f $dest/$marker ) ]]; then
    echo "cctl: refusing to overwrite an unmanaged plugin: $dest" >&2
    exit 1
fi

mkdir -p "$data/plugins"
stage=$(mktemp -d "$data/.default-apps.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cp -R -- "$upstream" "$stage/default-apps"
patch --batch --forward --fuzz=0 --no-backup-if-mismatch -d "$stage/default-apps" -p0 \
    < asset/noctalia/default-apps.patch
cp asset/noctalia/default-apps-gio.py "$stage/default-apps/candidates.py"
noctalia plugins lint "$stage/default-apps"
touch "$stage/default-apps/$marker"
if [[ -d $dest ]]; then
    if diff -qr "$dest" "$stage/default-apps" >/dev/null; then exit 0; fi
    mv -- "$dest" "$stage/old"
fi
if ! mv -- "$stage/default-apps" "$dest"; then
    if [[ -d $stage/old ]]; then mv -- "$stage/old" "$dest"; fi
    exit 1
fi
