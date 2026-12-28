#!/usr/bin/env bash
# Exercise the real restore worker without contacting GitHub or the system pacman database.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export XDG_STATE_HOME="$tmp/state" TMPDIR="$tmp/downloads" PATH="$tmp/bin:$PATH"
mkdir -p "$tmp/bin" "$TMPDIR" "$XDG_STATE_HOME"
record=$XDG_STATE_HOME/cctl/restored/winc
cat > "$tmp/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -eu
case ${!#} in
    */releases/latest) echo "https://github.com/Yunus4832/winc-right-sidebar/releases/tag/$TAG" ;;
    SHA256SUMS)
        printf payload | sha256sum | sed "s/ -$/ winc-right-sidebar-${TAG#v}-x86_64.pkg.tar.zst/" > SHA256SUMS ;;
    *.pkg.tar.zst) printf '%s' "${CONTENT-payload}" > "${!#}" ;;
    *) exit 1 ;;
esac
MOCK
cat > "$tmp/bin/pacman" <<'MOCK'
#!/usr/bin/env bash
set -eu
case $1 in
    -Q) cat "$XDG_STATE_HOME/pkg" ;;
    -Qp) echo "winc-right-sidebar ${TAG#v}" ;;
    -T) [[ $3 == winc && -s $XDG_STATE_HOME/pkg ]] ;;
    *) exit 1 ;;
esac
MOCK
cat > "$tmp/bin/sudo" <<'MOCK'
#!/usr/bin/env bash
set -eu
[[ $1 == pacman && $2 == -U && -f $5 ]]
echo "winc-right-sidebar ${TAG#v}" | tee "$XDG_STATE_HOME/pkg" >> "$XDG_STATE_HOME/calls"
MOCK
chmod +x "$tmp/bin/"*
export TAG=v0.4.0-1
./bin/cctl restore winc
grep -Fxq 'pacman|pacman|winc-right-sidebar' "$record"
./bin/cctl restore winc
TAG=v0.3.9-1 ./bin/cctl restore winc
[[ $(wc -l < "$XDG_STATE_HOME/calls") == 1 ]]
export TAG=v0.4.0-2
if CONTENT=corrupt ./bin/cctl restore winc; then exit 1; fi
[[ $(wc -l < "$XDG_STATE_HOME/calls") == 1 ]]
grep -Fxq 'pacman|pacman|winc-right-sidebar' "$record"
./bin/cctl restore winc
grep -Fxq 'winc-right-sidebar 0.4.0-2' "$XDG_STATE_HOME/pkg"
[[ -z $(ls -A "$TMPDIR") ]]
echo 'winc restore tests passed'
