#!/usr/bin/env bash

# Only names are emitted in quiet mode. Never pass headings or protected
# entries to a consumer such as pacman, even when --all was requested.
audit_emit() {
    local category=$1 name=$2 scope=$3 origin=${4:-$3}
    if [[ -n ${ignored[$scope:$name]+x} ]]; then
        (( show_all )) || return 0
        category=ignored
    fi
    if (( quiet )); then
        [[ $category == "$filter" ]] && printf '%s\n' "$name"
    else
        printf '%-12s %-8s %s\n' "$category" "$origin" "$name"
    fi
    return 0
}

audit_load() {
    local line kind source id entry deps name file count=0
    local -a packages
    local ignore=${XDG_CONFIG_HOME:-"$HOME/.config"}/cctl/audit-ignore
    local valid='^[[:alnum:]@_][[:alnum:]@._+-]*$'
    [[ ! -e $RESTORED || ( -d $RESTORED && -r $RESTORED && -x $RESTORED ) ]] ||
        fail "cannot read $RESTORED"
    for file in "$RESTORED"/*; do
        [[ -e $file || -L $file ]] || continue
        [[ -f $file && ! -L $file ]] || fail "invalid restore record: $file"
        while IFS= read -r line || [[ -n $line ]]; do
            IFS='|' read -r kind source id <<< "$line"
            case "$kind|$source" in
                'pacman|pacman'|'pacman|aur') kind=pacman ;;
                'flatpak|system'|'flatpak|user') kind=$source ;;
                'directory|local') [[ $id == /* ]] || fail "invalid record: $file"; continue ;;
                *) fail "invalid record: $file" ;;
            esac
            [[ $id =~ $valid ]] || fail "invalid package in $file"
            managed[$kind:$id]=1
        done < "$file" || fail "cannot read $file"
    done
    if [[ -e $ignore || -L $ignore ]]; then
        [[ -f $ignore ]] || fail "cannot read $ignore"
        while IFS= read -r line || [[ -n $line ]]; do
            [[ -z $line || $line == \#* ]] && continue
            kind=${line%%|*}
            id=${line#*|}
            [[ $line == *'|'* && $id =~ $valid ]] || fail "invalid entry in $ignore"
            case $kind in
                pacman|system|user) ignored[$kind:$id]=1 ;;
                flatpak) ignored[system:$id]=1; ignored[user:$id]=1 ;;
                *) fail "invalid source in $ignore" ;;
            esac
        done < "$ignore" || fail "cannot read $ignore"
    fi
    [[ $filter != flatpak ]] || return 0
    while IFS= read -r name || [[ -n $name ]]; do
        [[ -z $name || $name == \#* ]] && continue
        [[ $name =~ $valid ]] || fail 'invalid Arch baseline'
        managed[pacman:$name]=1
        (( ++count ))
    done < "$ROOT/asset/archlinux/packages" || fail 'cannot read Arch baseline'
    (( count )) || fail 'empty baseline'
    awk -F '|' 'NF != 7 {exit 1} END {if (!NR) exit 1}' "$REGISTRY" || fail 'invalid registry'
    while IFS='|' read -r entry _ _ deps _; do
        valid_name "$entry" || fail 'invalid configuration registry'
        IFS=, read -ra packages <<< "$deps"
        for name in "${packages[@]}"; do
            [[ $name =~ $valid ]] || fail "invalid dependency: $entry"
            managed[pacman:$name]=1
        done
    done < "$REGISTRY" || fail 'cannot read configuration registry'
}

audit_protected() {
    case $1 in
        base|base-devel|linux|linux-*|*-ucode|*-firmware*|mkinitcpio*|dracut*|systemd*|\
        grub*|efibootmgr|limine|refind|os-prober|cryptsetup|lvm2|mdadm|*fsprogs|*fs-tools|ntfs-3g|util-linux*|glibc|sudo|pacman*|\
        pam*|polkit*|greetd*|*greeter*|*fprint*|howdy*|networkmanager*|\
        openvpn*|openssh|autossh|iwd|dhcpcd|wpa_supplicant|wireguard-tools|tailscale|\
        nvidia*|mesa|vulkan-*|xf86-video-*|intel-media-driver|sof-firmware|xorg-server*|xorg-xwayland|xdg-desktop-portal-*|\
        accountsservice|upower|power-profiles-daemon|zram-generator) return 0 ;;
    esac
    return 1
}

audit_pacman() {
    local rows category name provides alias origin native_names
    local -A native=()
    # -Qn uses the configured sync databases. Unlike -Qm it also succeeds
    # on a normal Arch installation without any foreign packages.
    native_names=$(pacman -Qnq) || fail 'cannot query native packages'
    [[ -n $native_names ]] || fail 'empty native package list'
    while IFS= read -r name; do
        [[ $name =~ ^[[:alnum:]@_][[:alnum:]@._+-]*$ ]] || fail 'invalid native package name'
        native[$name]=1
    done <<< "$native_names"

    # A single local database snapshot includes both Provides and the
    # reverse dependency fields used by -Qdt. Reject incomplete records.
    rows=$(LC_ALL=C pacman -Qi | awk '
        BEGIN { RS=""; FS="\n" }
        {
            name=reason=provides=required=optional=""
            for (i=1;i<=NF;i++) {
                key=value=$i
                sub(/ +:.*/, "", key)
                sub(/^[^:]+: /, "", value)
                if (key=="Name") name=value
                if (key=="Install Reason") reason=value
                if (key=="Required By") required=value
                if (key=="Optional For") optional=value
                if (key=="Provides") provides=value
            }
            if (!name || !provides || !required || !optional) exit 1
            if (reason=="Explicitly installed") type="pacman"
            else if (reason=="Installed as a dependency for another package") {
                if (required!="None" || optional!="None") next
                type="orphans"
            } else exit 1
            print type, name, provides
        }
        END { if (!NR) exit 1 }
    ') || fail 'cannot read pacman package metadata'
    while read -r category name provides; do
        [[ -n $name && ( $filter == all || $filter == "$category" ) ]] || continue
        [[ $name =~ ^[[:alnum:]@_][[:alnum:]@._+-]*$ ]] || fail "invalid pacman result"
        [[ -z ${managed[pacman:$name]+x} ]] || continue
        local -a aliases
        read -ra aliases <<< "$provides"
        for alias in "${aliases[@]}"; do
            alias=${alias%%=*}
            [[ -z ${managed[pacman:$alias]+x} ]] || continue 2
        done
        origin=foreign
        if [[ -n ${native[$name]+x} ]]; then origin=native; fi
        [[ -z $origin_filter || $origin_filter == "$origin" ]] || continue
        if audit_protected "$name"; then category=protected; fi
        audit_emit "$category" "$name" pacman "$origin"
    done <<< "$rows"
}

audit_flatpak() {
    local apps id scope
    apps=$(flatpak list --app --columns=application,installation) || fail 'cannot list Flatpak applications'
    while IFS=$'\t' read -r id scope; do
        [[ -n $id ]] || continue
        [[ $id =~ ^[[:alnum:]_][[:alnum:]_.-]*$ && -n $scope ]] || fail 'invalid Flatpak result'
        [[ -z $installation || $scope == "$installation" ]] || continue
        [[ -z ${managed[$scope:$id]+x} ]] || continue
        audit_emit flatpak "$id" "$scope"
    done <<< "$apps"
}

cmd_audit() {
    local arg filter=all installation='' origin_filter='' quiet=0 show_all=0 output
    local -A managed=() ignored=()
    for arg in "$@"; do
        case $arg in
            --pacman|--orphans|--flatpak)
                [[ $filter == all ]] || fail 'choose one audit category'
                filter=${arg#--} ;;
            --native|--foreign)
                [[ -z $origin_filter ]] || fail 'choose one pacman source'
                origin_filter=${arg#--} ;;
            --user|--system)
                [[ -z $installation ]] || fail 'choose one Flatpak installation'
                installation=${arg#--} ;;
            --all) show_all=1 ;;
            -q|--quiet) quiet=1 ;;
            *) fail "unknown audit option: $arg" ;;
        esac
    done
    [[ -z $installation || $filter == flatpak ]] || fail 'scope requires --flatpak'
    [[ -z $origin_filter || $filter == pacman || $filter == orphans ]] ||
        fail 'source requires --pacman or --orphans'
    if (( quiet )); then
        [[ $filter != all && $show_all == 0 ]] || fail 'quiet audit needs one category and excludes --all'
        [[ $filter != flatpak || -n $installation ]] || fail 'quiet Flatpak audit needs --system or --user'
    fi
    audit_load
    # Buffer the entire result so a later failure cannot leak partial targets.
    output=$(
        if [[ $filter != flatpak ]]; then audit_pacman; fi
        if [[ $filter == flatpak ]] || { [[ $filter == all ]] && command -v flatpak >/dev/null; }; then
            audit_flatpak
        fi
    ) || return 1
    if (( !quiet )); then
        printf '%-12s %-8s %s\n' CATEGORY SOURCE PACKAGE
        note 'Review only: untracked packages may still be in use.'
    fi
    if [[ -n $output ]]; then printf '%s\n' "$output"; fi
}
