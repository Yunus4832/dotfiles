#!/usr/bin/env bash
# Isolate both the service manager and all privileged filesystem operations.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_STATE_HOME=$tmp/state PATH=$tmp/bin:$PATH
dir=$tmp/.config/mihomo
mkdir -p "$tmp/bin" "$dir/ui"
touch "$dir/ui/index.html" "$dir/config.yaml"
cp .config/mihomo/*-mihomo-service.sh "$dir/"
sed -i "s|^dropin=/etc/|dropin=$tmp/etc/|" "$dir/install-mihomo-service.sh"
file=$tmp/etc/systemd/system/mihomo.service.d/40-cctl.conf
grep -qF "dropin=$file" "$dir/install-mihomo-service.sh"
cat > "$tmp/bin/systemctl" <<'MOCK'
#!/usr/bin/env bash
set -eu
case $1 in
    show)
        case $4 in
            LoadState) echo loaded ;;
            FragmentPath) echo "$HOME/vendor.service" ;;
            DynamicUser) echo yes ;;
            StateDirectory) echo mihomo ;;
            ExecStartPre) echo 'path=/usr/lib/mihomo/start ;' ;;
            ExecStart) echo "argv[]=/usr/bin/mihomo -d ${START_DIR:-\$STATE_DIRECTORY} ;" ;;
            NeedDaemonReload) echo no ;;
            *) exit 2 ;;
        esac ;;
    is-enabled) [[ ! -e $HOME/disabled ]] ;;
    is-active) [[ ! -e $HOME/stopped ]] ;;
    start) rm -f "$HOME/stopped"; echo start >> "$HOME/log" ;;
    enable) rm -f "$HOME/disabled"; echo enable >> "$HOME/log" ;;
    *) echo "$1" >> "$HOME/log" ;;
esac
MOCK
printf '#!/bin/bash\nexec "$@"\n' > "$tmp/bin/pkexec"
printf '#!/bin/bash\n[[ ! -f $HOME/invalid ]]\n' > "$tmp/bin/mihomo"
chmod +x "$tmp/bin/"*
apply() { bash .cctl/hooks/mihomo-post.sh mihomo .config/mihomo "$dir"; }
reject() { if "$@" 2>/dev/null; then echo "unexpected success: $*" >&2; exit 1; fi; }

START_DIR=$dir apply
START_DIR=/other apply
touch "$tmp/invalid"
reject apply
rm "$tmp/invalid"
[[ ! -e $file && ! -e $tmp/log ]]
apply
apply
grep -Fxq "LoadCredential=config.yaml:$dir/config.yaml" "$file"
grep -Fxq "BindReadOnlyPaths=$dir/ui:/var/lib/mihomo/ui" "$file"
diff -u <(printf 'daemon-reload\nrestart\n') "$tmp/log"
echo changed > "$dir/config.yaml"
apply
[[ $(grep -c '^restart$' "$tmp/log") == 2 ]]
"$dir/uninstall-mihomo-service.sh"
[[ ! -e $file ]]
touch "$tmp/disabled" "$tmp/stopped"
apply
[[ $(tail -1 "$tmp/log") == daemon-reload ]]
"$dir/install-mihomo-service.sh"
[[ $(tail -1 "$tmp/log") == start ]]
touch "$dir/Country.mmdb"
echo 'ExecStart=/usr/bin/mihomo -d /etc/mihomo' > "$HOME/vendor.service"
START_DIR=/etc/mihomo apply
grep -Fxq 'DynamicUser=yes' "$file"
grep -Fxq 'ExecStart=/usr/bin/mihomo -d /var/lib/mihomo' "$file"
grep -Fxq "BindReadOnlyPaths=$dir/Country.mmdb:/var/lib/mihomo/Country.mmdb" "$file"
before=$(wc -l < "$tmp/log")
START_DIR=/var/lib/mihomo apply
[[ $(wc -l < "$tmp/log") == "$before" ]]
echo custom > "$file"
reject apply
reject "$dir/uninstall-mihomo-service.sh"
[[ $(cat "$file") == custom ]]
echo 'Mihomo service tests passed'
