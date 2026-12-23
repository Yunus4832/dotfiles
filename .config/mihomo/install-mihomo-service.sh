#!/usr/bin/env bash
set -euo pipefail

# cctl calls "apply" after local patches. A manual install also enables the unit.
action=${1:-install}
case $action in apply|install|uninstall) ;; *) exit 2 ;; esac
unit=mihomo.service
dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
dropin=/etc/systemd/system/mihomo.service.d/40-cctl.conf
stamp=${XDG_STATE_HOME:-"$HOME/.local/state"}/cctl/mihomo.sha256

fail() { echo "cctl: $*" >&2; exit 1; }
skip() {
    [[ $action == apply ]] || fail "$*"
    echo "cctl: $*; skipping service management" >&2
    exit 0
}
admin() {
    if (( EUID == 0 )); then "$@"
    elif command -v pkexec >/dev/null; then pkexec "$@"
    else sudo "$@"
    fi
}
render_credentials() {
    # Match the existing hand-installed drop-in byte for byte.
    cat <<CONF
[Service]
LoadCredential=
LoadCredential=config.yaml:$dir/config.yaml
BindReadOnlyPaths=$dir/ui:/var/lib/mihomo/ui
CONF
}

render_bin() {
    render_credentials
    cat <<'CONF'
DynamicUser=yes
StateDirectory=mihomo
StateDirectoryMode=0700
UMask=0077
ProtectHome=yes
NoNewPrivileges=yes
CapabilityBoundingSet=
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_RAW CAP_NET_BIND_SERVICE
AmbientCapabilities=
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_RAW CAP_NET_BIND_SERVICE
ExecStartPre=/usr/bin/install -m600 %d/config.yaml /var/lib/mihomo/config.yaml
ExecStart=
ExecStart=/usr/bin/mihomo -d /var/lib/mihomo
CONF
    printf 'BindReadOnlyPaths=%s/Country.mmdb:/var/lib/mihomo/Country.mmdb\n' "$dir"
}

command -v systemctl >/dev/null || skip "systemctl unavailable"
[[ $(systemctl show "$unit" -p LoadState --value) == loaded ]] || skip "$unit unavailable"
current=none
if [[ -L $dropin ]]; then
    fail "refusing to replace a symlink: $dropin"
elif [[ -e $dropin ]]; then
    if render_credentials | cmp -s - "$dropin"; then current=credentials
    elif render_bin | cmp -s - "$dropin"; then current=bin
    else fail "refusing to replace an unmanaged $dropin"
    fi
fi

if [[ $action == uninstall ]]; then
    [[ -f $dropin ]] || exit 0
    admin systemctl disable --now "$unit"
    admin rm -- "$dropin"
    admin systemctl daemon-reload
    rm -f -- "$stamp"
    exit 0
fi

if grep -qF '<SUBSCRIPTION_URL>' "$dir/config.yaml"; then
    skip "configure the subscription with a local patch first"
fi
# Detect the vendor unit even when our drop-in has replaced ExecStart.
start=$(systemctl show "$unit" -p ExecStart --value)
if [[ $start == *" -d $dir ;"* ]]; then
    mihomo -t -d "$dir" >/dev/null
    [[ $action == install ]] || exit 0
    admin systemctl enable --now "$unit"
    exit 0
fi
fragment=$(systemctl show "$unit" -p FragmentPath --value)
if [[ -f $fragment ]] && grep -Fxq 'ExecStart=/usr/bin/mihomo -d /etc/mihomo' "$fragment" &&
   [[ $start == *' -d /etc/mihomo ;'* || ( $current == bin && $start == *' -d /var/lib/mihomo ;'* ) ]]; then
    target=bin
    [[ -f $dir/Country.mmdb ]] || fail 'missing Country.mmdb'
elif [[ $(systemctl show "$unit" -p DynamicUser --value) == yes &&
        $(systemctl show "$unit" -p StateDirectory --value) == mihomo &&
        $start == *' -d $STATE_DIRECTORY ;'* &&
        $(systemctl show "$unit" -p ExecStartPre --value) == *'path=/usr/lib/mihomo/start ;'* ]]; then
    target=credentials
else
    skip "unrecognized $unit"
fi

# ':' separates bind paths, '%' expands unit specifiers. Never interpolate
# whitespace, escapes or directives into a privileged systemd configuration.
[[ $dir =~ ^/[a-zA-Z0-9_./-]+$ ]] || fail "unsupported systemd path: $dir"
[[ -f $dir/ui/index.html ]] || fail "missing UI; run cctl apply mihomo"
mihomo -t -d "$dir" >/dev/null || fail 'invalid Mihomo configuration'
umask 077
mkdir -p -- "$(dirname -- "$stamp")"
digest=$(sha256sum < "$dir/config.yaml")
changed=0
if [[ $current != "$target" ]]; then
    tmp=$(mktemp)
    trap 'rm -f -- "$tmp"' EXIT
    "render_$target" > "$tmp"
    admin install -Dm644 -- "$tmp" "$dropin"
    changed=1
fi
if (( changed )) || [[ $(systemctl show "$unit" -p NeedDaemonReload --value) == yes ]]; then
    admin systemctl daemon-reload
    changed=1
fi
if [[ $action == install ]] && ! systemctl is-enabled --quiet "$unit"; then
    admin systemctl enable "$unit"
fi
if ! systemctl is-active --quiet "$unit"; then
    if [[ $action == apply ]] && ! systemctl is-enabled --quiet "$unit"; then
        echo 'cctl: Mihomo configured but disabled; run install-mihomo-service.sh to enable' >&2
        exit 0
    fi
    admin systemctl start "$unit"
elif (( changed )) || [[ ! -f $stamp || $(<"$stamp") != "$digest" ]]; then
    admin systemctl restart "$unit"
fi
systemctl is-active --quiet "$unit" || fail "$unit not active"
printf '%s\n' "$digest" > "$stamp"
