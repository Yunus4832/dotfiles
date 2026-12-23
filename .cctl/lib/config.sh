#!/usr/bin/env bash

find_entries() {
    local wanted=$1
    awk -F '|' -v wanted="$wanted" '"x" $1 == "x" wanted { print; found=1 } END { if (!found) exit 1 }' "$REGISTRY"
}
package_satisfied() {
    local package=$1
    pacman -T -- "$package" >/dev/null 2>&1
}
check_dependencies() {
    local names=$1 package missing=()
    [ -n "$names" ] || return 0
    command -v pacman >/dev/null || return 0
    IFS=, read -r -a packages <<< "$names"
    for package in "${packages[@]}"; do
        [ -n "$package" ] || continue
        package_satisfied "$package" || missing+=("$package")
    done
    if [ "${#missing[@]}" -gt 0 ]; then
        note "missing packages: ${missing[*]}"
        note "install with: sudo pacman -S -- ${missing[*]} (or paru -S -- ${missing[*]} for AUR packages)"
        return 1
    fi
}
apply_patch_file() {
    local patchfile=$1 patchroot=$2
    patch --batch --forward --no-backup-if-mismatch --dry-run -d "$patchroot" -p0 < "$patchfile" >/dev/null || return 1
    patch --batch --forward --no-backup-if-mismatch -d "$patchroot" -p0 < "$patchfile" >/dev/null
}
directory_patch_root() {
    local patchfile=$1 dest=$2 first_path
    first_path=$(sed -n '/^--- / { s/^--- //; s/[[:space:]].*$//; p; q; }' "$patchfile")
    case $first_path in
        "$(basename -- "$dest")"/*) dirname -- "$dest" ;;
        *) printf '%s\n' "$dest" ;;
    esac
}
check_hook() {
    local path=$1
    [ -n "$path" ] || return 0
    case $path in
        /*|..|../*|*/../*|*/..) fail "unsafe hook path: $path" ;;
    esac
    [ -f "$ROOT/$path" ] || fail "hook missing: $ROOT/$path"
}
run_hook() {
    local phase=$1 path=$2 name=$3 source=$4 dest=$5
    [ -n "$path" ] || return 0
    note "running $phase hook for $name: $path"
    (cd -- "$ROOT" && bash "$path" "$name" "$source" "$dest")
}
apply_directory() {
    local name=$1 source=$2 dest=$3 secret=$4 patchfile patchroot secret_patch rc=0
    mkdir -p -- "$dest" || return 1
    cp -a -- "$source/." "$dest/" || return 1
    if [ "$rc" -eq 0 ]; then
        while IFS= read -r -d '' patchfile; do
            [ "$rc" -eq 0 ] || break
            patchroot=$(directory_patch_root "$patchfile" "$dest")
            apply_patch_file "$patchfile" "$patchroot" || rc=1
        done < <(find "$dest" -maxdepth 1 -type f -name '*.patch' -print0 | sort -z)
    fi
    if [ "$rc" -eq 0 ] && [ -n "$secret" ]; then
        if ! command -v sctl >/dev/null; then note "sctl is required for $name"; rc=1; fi
        secret_patch=$(mktemp)
        if [ "$rc" -eq 0 ]; then sctl get --output "$secret_patch" "$secret" || rc=1; fi
        if [ "$rc" -eq 0 ]; then
            patchroot=$(directory_patch_root "$secret_patch" "$dest")
            apply_patch_file "$secret_patch" "$patchroot" || rc=1
        fi
        rm -f -- "$secret_patch"
    fi
    if [ "$rc" -ne 0 ]; then
        note "failed to apply $name"
        return 1
    fi
}
list_entries() {
    awk -F '|' '
        !seen[$1]++ { names[++n]=$1 }
        { targets[$1]=targets[$1] "\t" $3 }
        END { for (i=1; i<=n; i++) print names[i] targets[names[i]] }
    ' "$REGISTRY"
}
# Keep list_entries machine-readable for completion and apply --all.
cmd_ls() {
    [ "$#" -le 1 ] || fail 'usage: cctl ls [--pretty | --tsv]'
    case ${1-} in
        --tsv) list_entries; return ;;
        --pretty) ;;
        '') if [[ ! -t 1 ]]; then list_entries; return; fi ;;
        *) fail 'usage: cctl ls [--pretty | --tsv]' ;;
    esac

    local cols=${COLUMNS:-}
    if [[ ! $cols =~ ^[1-9][0-9]*$ ]]; then
        cols=$(tput cols 2>/dev/null || true)
        [[ $cols =~ ^[1-9][0-9]*$ ]] || cols=80
    fi
    list_entries | awk -F '\t' -v cols="$cols" '
        # Prefer wrapping after a slash, keeping continuation lines aligned.
        function emit(prefix, text,    indent, room, part, cut) {
            indent = length(prefix)
            room = cols - indent
            while (length(text) > room) {
                part = substr(text, 1, room)
                cut = match(part, /[^/]*$/) - 1
                if (cut <= 2) cut = room
                print prefix substr(text, 1, cut)
                prefix = sprintf("%*s", indent, "")
                text = substr(text, cut + 1)
            }
            print prefix text
        }
        {
            rows[NR] = $0
            if (length($1) > width) width = length($1)
        }
        END {
            # Stack the name above its paths if fewer than 30 columns remain.
            stacked = cols < width + 35
            for (r = 1; r <= NR; r++) {
                $0 = rows[r]
                if (stacked) emit("", $1)
                for (i = 2; i <= NF; i++) {
                    name = i == 2 ? $1 : ""
                    branch = NF == 2 ? "   " : (i == NF ? "└─ " : "├─ ")
                    prefix = stacked ? "" : sprintf("%-*s  ", width, name)
                    if (cols < 5) branch = ""
                    emit(prefix branch, $i)
                }
            }
        }
    '
}
apply_entry() {
    local rows row name source target packages pre_hook post_hook secret extra
    valid_name "$1" || fail "invalid configuration name: $1"
    rows=$(find_entries "$1") || fail "unknown configuration: $1"
    # Check every mapping before writing any target in this group.
    while IFS='|' read -r name source target packages pre_hook post_hook secret extra; do
        [ -n "$source" ] && [ -z "$extra" ] || fail "invalid registry entry: $name"
        [ -e "$ROOT/$source" ] || fail "source missing: $ROOT/$source"
        expand_target "$target" >/dev/null || return 1
        check_hook "$pre_hook"
        check_hook "$post_hook"
        check_dependencies "$packages" || return 1
    done <<< "$rows"
    local -a mappings
    mapfile -t mappings <<< "$rows"
    for row in "${mappings[@]}"; do
        apply_mapping "$row" || return 1
    done
}
apply_mapping() {
    local name source target packages pre_hook post_hook secret dest backup patchroot patchfile rc=0
    IFS='|' read -r name source target packages pre_hook post_hook secret <<< "$1"
    source="$ROOT/$source"
    dest=$(expand_target "$target") || return 1
    patchroot=$(dirname -- "$dest")
    mkdir -p -- "$patchroot" || return 1
    run_hook pre "$pre_hook" "$name" "$source" "$dest" || return 1
    if [ -d "$source" ]; then
        apply_directory "$name" "$source" "$dest" "$secret" || return 1
        run_hook post "$post_hook" "$name" "$source" "$dest" || { note "failed to apply $name (post hook)"; return 1; }
        note "applied $name -> $dest"
        return
    fi
    backup=$(mktemp -d) || return 1
    if [ -e "$dest" ] || [ -L "$dest" ]; then
        cp -a -- "$dest" "$backup/original" || { rm -rf -- "$backup"; return 1; }
    fi
    # Keep user patches outside the source repository and reapply them after replacement.
    if [ -d "$dest" ]; then
        mkdir -p "$backup/patches"
        find "$dest" -maxdepth 1 -type f -name '*.patch' -exec cp -a -- '{}' "$backup/patches/" \;
    elif [ -f "$dest.patch" ]; then
        mkdir -p "$backup/patches"
        cp -a -- "$dest.patch" "$backup/patches/"
    fi
    rm -rf -- "$dest" || rc=1
    if [ "$rc" -eq 0 ]; then cp -a -- "$source" "$dest" || rc=1; fi
    if [ "$rc" -eq 0 ] && [ -d "$backup/patches" ]; then
        while IFS= read -r -d '' patchfile; do
            if [ -d "$source" ]; then patchroot=$(directory_patch_root "$patchfile" "$dest"); fi
            apply_patch_file "$patchfile" "$patchroot" || { rc=1; break; }
        done < <(find "$backup/patches" -maxdepth 1 -type f -name '*.patch' -print0 | sort -z)
    fi
    if [ "$rc" -eq 0 ] && [ -n "$secret" ]; then
        command -v sctl >/dev/null || { note "sctl is required for $name"; rc=1; }
        patchfile="$backup/secret.patch"
        if [ "$rc" -eq 0 ]; then sctl get --output "$patchfile" "$secret" || rc=1; fi
        if [ "$rc" -eq 0 ]; then
            if [ -d "$source" ]; then patchroot=$(directory_patch_root "$patchfile" "$dest"); fi
            apply_patch_file "$patchfile" "$patchroot" || rc=1
        fi
    fi
    if [ "$rc" -eq 0 ]; then run_hook post "$post_hook" "$name" "$source" "$dest" || rc=1; fi
    if [ "$rc" -ne 0 ]; then
        rm -rf -- "$dest"
        if [ -e "$backup/original" ] || [ -L "$backup/original" ]; then cp -a -- "$backup/original" "$dest"; fi
        rm -rf -- "$backup"
        note "failed to apply $name; previous configuration restored"
        return 1
    fi
    rm -rf -- "$backup"
    note "applied $name -> $dest"
}
cmd_add() {
    [ "$#" -ge 2 ] || fail 'add needs NAME SOURCE [TARGET] [PACKAGE...]'
    local name=$1 input=$2 target= package rel source_abs target_abs home_abs joined= existing_name existing_source existing_target rest
    shift 2
    valid_name "$name" || fail 'invalid configuration name'
    [ "$name" != vim ] || fail 'vim is a reserved configuration'
    [ -e "$input" ] || fail "source not found: $input"
    source_abs="$(cd -- "$(dirname -- "$input")" && pwd -P)/$(basename -- "$input")"
    case ${1:-} in
        /*|'~/'*) target=$1; shift ;;
        *)
            case $source_abs in
                "$ROOT"|"$ROOT"/*) fail 'source is in this repository; specify TARGET explicitly' ;;
            esac
            case $source_abs in
                "$HOME") target='~' ;;
                "$HOME"/*) target="~/${source_abs#"$HOME"/}" ;;
                *) target=$source_abs ;;
            esac
            ;;
    esac
    expand_target "$target" >/dev/null
    for package in "$@"; do valid_name "$package" || fail "invalid package name: $package"; done
    [[ $target != *"|"* && $target != *$'\n'* ]] || fail 'invalid target path'
    home_abs=$(realpath -m -- "$HOME")
    target_abs=$(realpath -m -- "$(expand_target "$target")")
    while IFS='|' read -r existing_name existing_source existing_target rest; do
        [ -n "$existing_name" ] || continue
        existing_target=$(realpath -m -- "$(expand_target "$existing_target")")
        if [[ $target_abs/ == "$existing_target/"* || $existing_target/ == "$target_abs/"* ]]; then
            fail "target overlaps $existing_name: $target"
        fi
    done < "$REGISTRY"
    case $target_abs in
        "$home_abs"/*)
            rel=${target_abs#"$home_abs"/}
            case $rel in */*) ;; *) rel="$name/$rel" ;; esac
            ;;
        /*) rel="$name/$(basename -- "$target_abs")" ;;
        *) fail "invalid target: $target" ;;
    esac
    [ "$target_abs" != "$home_abs" ] || fail 'refusing to register an entire HOME directory'
    [ ! -e "$ROOT/$rel" ] && [ ! -L "$ROOT/$rel" ] || fail "repository path already exists: $rel"
    mkdir -p -- "$(dirname -- "$ROOT/$rel")"
    cp -a -- "$input" "$ROOT/$rel"
    if [ "$#" -gt 0 ]; then joined=$(IFS=,; printf '%s' "$*"); fi
    printf '%s|%s|%s|%s|||\n' "$name" "$rel" "$target" "$joined" >> "$REGISTRY"
    note "added $name; review and commit repository changes"
}
cmd_hook() {
    [ "$#" -eq 3 ] || fail 'usage: cctl hook NAME pre|post SCRIPT|--remove'
    local name=$1 phase=$2 input=$3 field path tmp
    valid_name "$name" || fail 'invalid configuration name'
    find_entries "$name" >/dev/null || fail "unknown configuration: $name"
    case $phase in pre) field=5 ;; post) field=6 ;; *) fail 'hook phase must be pre or post' ;; esac
    if [ "$input" = --remove ]; then
        path=
    else
        [ -f "$input" ] || fail "hook script not found: $input"
        path=".cctl/hooks/$name-$phase.sh"
        if [ "$(realpath -- "$input")" != "$(realpath -m -- "$ROOT/$path")" ]; then
            cp -- "$input" "$ROOT/$path"
        fi
    fi
    tmp=$(mktemp "$ROOT/.cctl/entries.XXXXXX")
    awk -F '|' -v OFS='|' -v name="$name" -v field="$field" -v path="$path" '
        NF != 7 { exit 1 }
        "x" $1 == "x" name { $field=path }
        { print $1,$2,$3,$4,$5,$6,$7 }
    ' "$REGISTRY" > "$tmp" || { rm -f -- "$tmp"; fail 'invalid registry format'; }
    mv -- "$tmp" "$REGISTRY"
    note "registered $phase hook for $name: ${path:-removed}"
}
cmd_remove() {
    [ "$#" -eq 1 ] || fail 'remove needs NAME'
    local name=$1 rows source tmp other path rest
    local -a sources=()
    valid_name "$name" || fail 'invalid configuration name'
    [ "$name" != vim ] || fail 'vim is a reserved configuration'
    rows=$(find_entries "$name") || fail "unknown configuration: $name"
    while IFS='|' read -r _ source rest; do
        case /$source/ in
            *//*|*/./*|*/../*) fail "unsafe source path in registry: $source" ;;
        esac
        path=$(realpath -m -- "$ROOT/$source") || fail "invalid source: $source"
        [[ $path == "$ROOT/"* ]] || fail "source outside repository: $source"
        sources+=("$ROOT/$source")
        while IFS='|' read -r other path rest; do
            [ "$other" != "$name" ] || continue
            if [[ $source/ == "$path/"* || $path/ == "$source/"* ]]; then
                fail "source overlaps $other: $source"
            fi
        done < "$REGISTRY"
    done <<< "$rows"
    tmp=$(mktemp "$ROOT/.cctl/entries.XXXXXX")
    awk -F '|' -v name="$name" '"x" $1 != "x" name' "$REGISTRY" > "$tmp"
    mv -- "$tmp" "$REGISTRY"
    rm -rf -- "${sources[@]}"
    note "removed $name from registry; deployed files were left in place"
}

cmd_apply() {
    (( $# )) || fail 'apply needs NAME or --all'
    local result=0 name
    local -a names=("$@")
    if [[ $1 == --all ]]; then
        (( $# == 1 )) || fail '--all cannot be combined with names'
        mapfile -t names < <(list_entries | cut -f1)
    fi
    for name in "${names[@]}"; do
        [[ -n $name ]] || continue
        apply_entry "$name" || result=1
    done
    return "$result"
}
