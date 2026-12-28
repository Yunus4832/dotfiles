#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/conf" XDG_STATE_HOME="$tmp/state"
export PATH="$tmp/tools:$PATH" DB="$tmp/db"
repo="$tmp/test repo"
mkdir -p "$HOME" "$repo/.cctl" "$repo/asset/archlinux" "$tmp/tools" "$XDG_CONFIG_HOME/cctl"
cp -r bin "$repo/"
cp -r .cctl/{lib,restore} "$repo/.cctl/"
cd "$repo"
state=$XDG_STATE_HOME/cctl/restored
ignore=$XDG_CONFIG_HOME/cctl/audit-ignore
reject() {
    if "$@" > "$tmp/out" 2> "$tmp/err"; then
        echo "unexpected success: $*" >&2
        exit 1
    fi
    [[ ! -s $tmp/out ]]
}

# No system package manager is called by the fixtures.
cat > "$tmp/tools/pacman" <<'MOCK'
#!/usr/bin/env bash
set -eu
case $1 in
    -T)
        grep -Fxq -- "$3" "$DB" || exit 127 ;;
    -Q) grep -Fxq -- "$3" "$DB" ;;
    -S)
        echo "$4" >> "$DB.calls"
        [[ $4 != fail ]] || exit 1
        echo "$4" >> "$DB" ;;
    -Qnq)
        grep -vxE 'addon|ignored|orphan' "$DB"
        [[ ! -f $DB.source-error ]] ;;
    -Qi)
        while read -r name; do
            reason='Explicitly installed'
            provides=None
            case $name in
                vim-provider) provides='xxd vim=9.0' ;;
                orphan|base-dep) reason='Installed as a dependency for another package' ;;
            esac
            printf 'Name            : %s\nProvides        : %s\n' "$name" "$provides"
            printf 'Required By     : None\nOptional For    : None\nInstall Reason  : %s\n\n' "$reason"
        done < "$DB"
        [[ ! -f $DB.error ]] ;;
    *) exit 2 ;;
esac
MOCK
cat > "$tmp/tools/flatpak" <<'MOCK'
#!/usr/bin/env bash
set -eu
case $1 in
    list)
        if [[ $2 == --system ]]; then
            awk '$2=="system"{print $1}' "$DB.flat"
        else
            cat "$DB.flat"
        fi
        [[ ! -f $DB.flat-error ]] ;;
    install)
        [[ $2 == --system && $3 == --app && $4 == flathub ]]
        printf '%s\tsystem\n' "$5" >> "$DB.flat" ;;
    *) exit 2 ;;
esac
MOCK
printf '#!/bin/bash\nexec "$@"\n' > "$tmp/tools/sudo"
ln -s pacman "$tmp/tools/paru"
chmod +x "$tmp/tools/"*
printf '%s\n' vim-provider base-dep grub dep other ignored orphan trial > "$DB"
printf 'org.blender.Blender\tuser\norg.example.App\tsystem\n' > "$DB.flat"
printf 'vim\nbase-dep\n' > asset/archlinux/packages
printf 'test|sample|~/.sample|dep,other|||\n' > .cctl/entries
echo 'pacman|ignored' > "$ignore"

# Existing commands, paths with spaces and both launcher types.
echo hello > sample
./bin/cctl apply test
cmp sample "$HOME/.sample"
for mode in --copy --user; do
    ./bin/cctl install "$mode"
    "$HOME/.local/bin/cctl" ls --tsv | grep -q test
    ./bin/cctl uninstall
done
if command -v zsh >/dev/null; then ./bin/cctl cmp zsh | zsh -n; fi

cat > .cctl/restore/custom.sh <<'ITEM'
[[ $1 == "$PWD" && $2 == "$PWD/asset/custom" ]]
restore_pacman trial
restore_aur addon
ITEM
./bin/cctl restore --list > "$tmp/items"
grep -Fxq $'custom\t-' "$tmp/items"
[[ ! -e $state ]]
reject ./bin/cctl restore ../bad
reject ./bin/cctl restore custom unknown
[[ ! -e $DB.calls ]]
./bin/cctl restore custom blender freecad
./bin/cctl restore custom blender freecad
[[ $(cat "$DB.calls") == addon ]]
[[ $(wc -l < "$DB.flat") == 3 ]]
[[ $(wc -l < "$state/custom") == 2 ]]
grep -Fxq 'flatpak|user|org.blender.Blender' "$state/blender"
grep -Fxq 'flatpak|system|org.freecad.FreeCAD' "$state/freecad"

cp "$state/custom" "$tmp/previous"
printf 'restore_pacman fail\nrestore_pacman should-not-run\n' > .cctl/restore/custom.sh
reject ./bin/cctl restore custom firefox
cmp "$tmp/previous" "$state/custom"
[[ -f $state/firefox ]]
! grep -q should-not-run "$DB.calls"
./bin/cctl restore --list > "$tmp/items"
grep -Fxq $'custom\trecorded' "$tmp/items"

[[ -z $(./bin/cctl audit --pacman -q) ]]
[[ $(./bin/cctl audit --orphans -q) == orphan ]]
[[ $(./bin/cctl audit --flatpak --system -q) == org.example.App ]]
[[ -z $(./bin/cctl audit --flatpak --user -q) ]]
./bin/cctl audit --all > "$tmp/all"
grep -q '^protected .*grub$' "$tmp/all"
grep -q '^ignored .*ignored$' "$tmp/all"
./bin/cctl restore --forget custom
diff -u <(printf 'trial\naddon\n') <(./bin/cctl audit --pacman -q)
[[ $(./bin/cctl audit --pacman --native -q) == trial ]]
[[ $(./bin/cctl audit --foreign --pacman -q) == addon ]]
[[ $(./bin/cctl audit --orphans --foreign -q) == orphan ]]
[[ -z $(./bin/cctl audit --orphans --native -q) ]]
./bin/cctl audit --pacman --all > "$tmp/sources"
grep -Eq '^pacman +native +trial$' "$tmp/sources"
grep -Eq '^pacman +foreign +addon$' "$tmp/sources"
grep -Eq '^ignored +foreign +ignored$' "$tmp/sources"
grep -Eq '^protected +native +grub$' "$tmp/sources"
reject ./bin/cctl audit --native
reject ./bin/cctl audit --pacman --native --foreign
reject ./bin/cctl audit --flatpak --foreign
touch "$DB.source-error"
reject ./bin/cctl audit --pacman --foreign -q
reject ./bin/cctl audit --pacman -q
[[ $(./bin/cctl audit --flatpak --system -q) == org.example.App ]]
rm "$DB.source-error"
reject ./bin/cctl audit -q
reject ./bin/cctl audit --flatpak -q
reject ./bin/cctl audit --orphans --pacman -q
reject ./bin/cctl audit --pacman --all -q
touch "$DB.error"
reject ./bin/cctl audit --pacman -q
rm "$DB.error"
touch "$DB.flat-error"
reject ./bin/cctl audit --flatpak --system -q
reject ./bin/cctl audit
rm "$DB.flat-error"
./bin/cctl restore sqlmux
./bin/cctl restore sqlmux
grep -Fxq "pacman|aur|sqlmux-bin" "$state/sqlmux"
[[ $(grep -Fxc sqlmux-bin "$DB.calls") == 1 ]]
./bin/cctl audit --pacman -q > "$tmp/after-sqlmux"
[[ $(grep -Fxc sqlmux-bin "$tmp/after-sqlmux") == 0 ]]
echo 'pacman|invalid|bad' > "$state/bad"
reject ./bin/cctl audit --pacman -q
echo 'cctl tests passed'
