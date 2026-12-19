#!/usr/bin/env bash
set -euo pipefail

asset_dir=$2
[ -r /etc/os-release ] || { printf 'cctl: cannot identify this distribution\n' >&2; exit 1; }
ID= ID_LIKE=
# shellcheck source=/dev/null
. /etc/os-release
[[ $ID == arch || " $ID_LIKE " == *' arch '* ]] || { printf 'cctl: archlinux restore requires Arch Linux or an Arch-based distribution\n' >&2; exit 1; }
command -v pacman >/dev/null || { printf 'cctl: pacman is required\n' >&2; exit 1; }

packages=() official=() aur=() missing=() skip=()
while IFS= read -r package || [ -n "$package" ]; do
    [[ -z $package || $package == \#* ]] && continue
    packages+=("$package")
done < "$asset_dir/packages"

# -T accepts providers (e.g. gvim for vim) and returns 127 for unmet dependencies.
check_missing() {
    local output status
    missing=()
    output=$(pacman -T -- "${packages[@]}") && return 0
    status=$?
    [[ $status == 127 && -n $output ]] || exit "$status"
    mapfile -t missing <<< "$output"
}

install_group() {
    local kind=$1 package status
    shift
    (( $# )) || return 0
    local -a installer=(sudo pacman)
    if [[ $kind == aur ]]; then
        if ! command -v paru >/dev/null; then
            printf 'cctl: packages outside sync databases require paru: %s\n' "$*" >&2
            return 0
        fi
        installer=(paru)
    fi
    "${installer[@]}" -S --needed -- "$@" && return 0
    status=$?
    (( status < 128 )) || exit "$status"
    (( $# > 1 )) || return 0
    printf 'cctl: batch failed, retrying remaining packages individually (Ctrl-C to stop)\n' >&2
    for package in "$@"; do
        pacman -T -- "$package" >/dev/null && continue
        "${installer[@]}" -S --needed -- "$package" && continue
        status=$?
        (( status < 128 )) || exit "$status"
        printf 'cctl: skipped %s\n' "$package" >&2
    done
}

state_dir=${XDG_STATE_HOME:-"$HOME/.local/state"}/cctl
report=$state_dir/archlinux-skipped
mkdir -p -- "$state_dir"
read -r -a skip <<< "${CCTL_RESTORE_SKIP:-}"
check_missing
for package in "${missing[@]}"; do
    for excluded in "${skip[@]}"; do
        [[ $package != "$excluded" ]] || continue 2
    done
    if pacman -Si -- "$package" >/dev/null 2>&1; then
        official+=("$package")
    else
        aur+=("$package")
    fi
done

install_group official "${official[@]}"
install_group aur "${aur[@]}"
check_missing
if (( ${#missing[@]} )); then
    printf '%s\n' "${missing[@]}" > "$report"
    printf 'cctl: still missing: %s\ncctl: saved to %s\n' "${missing[*]}" "$report" >&2
    exit 1
fi
: > "$report"
printf 'cctl: all base packages installed\n' >&2
