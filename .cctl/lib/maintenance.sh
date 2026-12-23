#!/usr/bin/env bash

require_clean_git() {
    git -C "$ROOT" diff --quiet && git -C "$ROOT" diff --cached --quiet && [ -z "$(git -C "$ROOT" ls-files --others --exclude-standard)" ] || fail 'working tree is not clean'
}
cmd_push() {
    git -C "$ROOT" add -A
    if ! git -C "$ROOT" diff --cached --quiet; then
        git -C "$ROOT" commit -m "${1:-Update configurations}"
    fi
    git -C "$ROOT" push origin "$(git -C "$ROOT" branch --show-current)"
}
cmd_pull() {
    require_clean_git
    local branch remote
    branch=$(git -C "$ROOT" branch --show-current)
    [ -n "$branch" ] || fail 'pull requires a branch'
    git -C "$ROOT" fetch origin "$branch"
    remote=FETCH_HEAD
    if git -C "$ROOT" merge-base --is-ancestor HEAD "$remote"; then
        git -C "$ROOT" merge --ff-only "$remote"
    elif git -C "$ROOT" merge-base --is-ancestor "$remote" HEAD; then
        note 'local branch is ahead of remote; nothing to pull'
    else
        fail 'local and remote histories diverged (or the remote was rewritten). Inspect and reconcile them with Git.'
    fi
}
cmd_compact() {
    require_clean_git
    local branch old remote new
    branch=$(git -C "$ROOT" branch --show-current)
    [ -n "$branch" ] || fail 'compact requires a branch'
    git -C "$ROOT" fetch origin "$branch"
    remote=$(git -C "$ROOT" rev-parse FETCH_HEAD)
    old=$(git -C "$ROOT" rev-parse HEAD)
    [ "$old" = "$remote" ] || fail 'local and remote differ; pull or push first'
    new=$(git -C "$ROOT" commit-tree "$(git -C "$ROOT" rev-parse HEAD^{tree})" -m 'Compact configuration history')
    git -C "$ROOT" update-ref "refs/heads/$branch" "$new" "$old"
    git -C "$ROOT" reset --hard "$new" >/dev/null
    git -C "$ROOT" push --force-with-lease origin "$branch"
    note "compacted $branch to one commit"
}
cmd_install() {
    local scope=user copy=0 parent destination quoted_root
    local -a run=()
    while [ "$#" -gt 0 ]; do
        case $1 in
            --user) scope=user ;;
            --system) scope=system ;;
            --copy) copy=1 ;;
            --force) ;; # Replacing an existing launcher is the default.
            *) fail "unknown install option: $1" ;;
        esac
        shift
    done
    if [ "$scope" = user ]; then parent="$HOME/.local/bin"; else parent=/usr/local/bin; fi
    destination="$parent/cctl"
    if [ "$scope" = system ] && [ ! -w "$parent" ]; then run=(sudo); fi
    "${run[@]}" mkdir -p -- "$parent"
    if [ -e "$destination" ] || [ -L "$destination" ]; then
        "${run[@]}" rm -f -- "$destination"
    fi
    if [ "$copy" = 1 ]; then
        printf -v quoted_root '%q' "$ROOT"
        printf '#!/usr/bin/env bash\nCCTL_REPO=%s\n# cctl launcher for this repository\nexec "$CCTL_REPO/bin/cctl" "$@"\n' "$quoted_root" | "${run[@]}" tee "$destination" >/dev/null
        "${run[@]}" chmod 755 "$destination"
    else
        "${run[@]}" ln -s -- "$SCRIPT_REAL" "$destination"
    fi
    note "installed $destination"
    if [ "$scope" = user ] && [[ :$PATH: != *":$parent:"* ]]; then
        note "add $parent to PATH to invoke cctl directly"
    fi
}
cmd_uninstall() {
    local scope=user force=0 parent destination actual owned=0 quoted_root
    local -a run=()
    while [ "$#" -gt 0 ]; do
        case $1 in
            --user) scope=user ;;
            --system) scope=system ;;
            --force) force=1 ;;
            *) fail "unknown uninstall option: $1" ;;
        esac
        shift
    done
    if [ "$scope" = user ]; then parent="$HOME/.local/bin"; else parent=/usr/local/bin; fi
    destination="$parent/cctl"
    [ -e "$destination" ] || [ -L "$destination" ] || { note "not installed: $destination"; return; }
    if [ -L "$destination" ]; then
        actual=$(readlink -f -- "$destination" 2>/dev/null || true)
        [ "$actual" = "$SCRIPT_REAL" ] && owned=1
    else
        printf -v quoted_root '%q' "$ROOT"
    fi
    if [ -f "$destination" ] && [ ! -L "$destination" ] \
        && grep -Fqx '# cctl launcher for this repository' "$destination" 2>/dev/null \
        && grep -Fqx "CCTL_REPO=$quoted_root" "$destination" 2>/dev/null \
        && grep -Fqx 'exec "$CCTL_REPO/bin/cctl" "$@"' "$destination" 2>/dev/null; then
        owned=1
    fi
    [ "$owned" = 1 ] || [ "$force" = 1 ] || fail "refusing to remove an unrecognized launcher (use --force): $destination"
    if [ "$scope" = system ] && [ ! -w "$parent" ]; then run=(sudo); fi
    "${run[@]}" rm -f -- "$destination"
    note "removed $destination; repository files were kept"
}
