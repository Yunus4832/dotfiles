#!/usr/bin/env bash

# The worker sources this module in a separate Bash process for each item.
restore_record() {
    local kind=$1 source=$2 id=$3
    [[ -n $id && $id != *'|'* && $id != *$'\n'* ]] || return 1
    case "$kind|$source" in
        'pacman|pacman'|'pacman|aur'|'flatpak|system'|'flatpak|user')
            [[ $id =~ ^[[:alnum:]@_][[:alnum:]@._+-]*$ ]] || return 1 ;;
        'directory|local') [[ $id == /* && -d $id ]] || return 1 ;;
        *) return 1 ;;
    esac
    printf '%s|%s|%s\n' "$kind" "$source" "$id" >> "$CCTL_RECORD"
}

restore_package() {
    local source=$1 package=$2 status
    if pacman -T -- "$package" >/dev/null; then
        :
    else
        status=$?
        (( status == 127 )) || return "$status"
        if [[ $source == aur ]]; then
            paru -S --needed -- "$package"
        else
            sudo pacman -S --needed -- "$package"
        fi
        pacman -T -- "$package" >/dev/null
    fi
    restore_record pacman "$source" "$package"
}
restore_pacman() { restore_package pacman "$1"; }
restore_aur() { restore_package aur "$1"; }

restore_flatpak() {
    local id=$1 apps scope
    apps=$(flatpak list --app --columns=application,installation)
    for scope in system user; do
        if grep -Fxq -- "$id"$'\t'"$scope" <<< "$apps"; then
            restore_record flatpak "$scope" "$id"
            return
        fi
    done
    flatpak install --system --app flathub "$id"
    apps=$(flatpak list --system --app --columns=application)
    grep -Fxq -- "$id" <<< "$apps"
    restore_record flatpak system "$id"
}

restore_list() {
    local script name state
    for script in "$ROOT"/.cctl/restore/*.sh; do
        [[ -f $script ]] || continue
        name=${script##*/}
        name=${name%.sh}
        valid_name "$name" || continue
        state=-
        if [[ -f $RESTORED/$name ]]; then state=recorded; fi
        printf '%s\t%s\n' "$name" "$state"
    done
}

restore_one() (
    local name=$1 tmp
    tmp=$(mktemp "$RESTORED/.tmp.XXXXXXXX") || exit 1
    trap 'rm -f -- "$tmp"' EXIT
    CCTL_RECORD="$tmp" bash -eu -o pipefail -c '
        source "$1/.cctl/lib/restore.sh"
        source "$0"
    ' "$ROOT/.cctl/restore/$name.sh" "$ROOT" "$ROOT/asset/$name" || exit "$?"
    mv -fT -- "$tmp" "$RESTORED/$name"
)

cmd_restore() {
    local name status
    local -a failed=()
    (( $# )) || fail 'restore needs NAME... or --list'
    case $1 in
        --list) (( $# == 1 )) || fail 'usage: cctl restore --list'; restore_list; return ;;
        --forget)
            (( $# == 2 )) && valid_name "$2" || fail 'usage: cctl restore --forget NAME'
            rm -f -- "$RESTORED/$2"
            return ;;
    esac
    for name in "$@"; do
        valid_name "$name" || fail "invalid restore name: $name"
        [[ -f $ROOT/.cctl/restore/$name.sh ]] || fail "unknown restore script: $name"
    done
    mkdir -p -- "$RESTORED"
    for name in "$@"; do
        note "restoring $name"
        restore_one "$name" && continue
        status=$?
        (( status < 128 )) || return "$status"
        failed+=("$name")
    done
    if (( ${#failed[@]} )); then
        note "restore failed: ${failed[*]}"
        return 1
    fi
}

# Run the repository's own deployment without retaining a working tree.
restore_git_deploy() (
    local checkout
    checkout=$(mktemp -d)
    trap 'rm -rf -- "$checkout"' EXIT
    git clone --depth=1 --single-branch -- "$1" "$checkout"
    cd -- "$checkout"
    ./deploy.sh
)
