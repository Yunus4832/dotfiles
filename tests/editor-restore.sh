#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" TMPDIR="$tmp/clone area" XDG_STATE_HOME="$tmp/state"
export GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
mkdir -p "$HOME" "$TMPDIR"
git config --global url."file://$tmp/".insteadOf https://github.com/Yunus4832/
for name in vim-config emacs-config; do
    repo="$tmp/$name.git"
    git init -q "$repo"
    cat > "$repo/deploy.sh" <<'DEPLOY'
#!/usr/bin/env bash
set -eu
test "$(git rev-parse --is-shallow-repository)" = true
test -z "${FAIL_DEPLOY:-}"
cat name >> "$HOME/log"
DEPLOY
    chmod +x "$repo/deploy.sh"
    git -C "$repo" add deploy.sh
    git -C "$repo" -c user.name=test -c user.email=test@example.org commit -qm initial
    echo "$name" > "$repo/name"
    git -C "$repo" add name
    git -C "$repo" -c user.name=test -c user.email=test@example.org commit -qm config
done
./bin/cctl restore vim-config emacs-config
./bin/cctl restore vim-config
diff -u <(printf '%s\n' vim-config emacs-config vim-config) "$HOME/log"
[[ -z $(ls -A "$TMPDIR") ]]
./bin/cctl restore --forget vim-config
if FAIL_DEPLOY=1 ./bin/cctl restore vim-config; then exit 1; fi
[[ ! -e "$XDG_STATE_HOME/cctl/restored/vim-config" && -z $(ls -A "$TMPDIR") ]]
mv "$tmp/vim-config.git" "$tmp/offline"
if ./bin/cctl restore vim-config; then exit 1; fi
[[ -z $(ls -A "$TMPDIR") && $(wc -l < "$HOME/log") == 3 ]]
