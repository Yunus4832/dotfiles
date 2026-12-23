#!/usr/bin/env bash

cmd_restore() {
    [ "$#" -eq 1 ] || fail 'restore needs one script name'
    valid_name "$1" || fail 'invalid restore script name'
    [ -f "$ROOT/.cctl/restore/$1.sh" ] || fail "unknown restore script: $1"
    [ -d "$ROOT/asset/$1" ] || fail "restore assets missing: $ROOT/asset/$1"
    bash "$ROOT/.cctl/restore/$1.sh" "$ROOT" "$ROOT/asset/$1"
}
