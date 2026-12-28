#!/usr/bin/env bash
set -euo pipefail

package=winc-right-sidebar
releases=https://github.com/Yunus4832/$package/releases
[[ $(uname -m) == x86_64 ]] || { echo 'winc: requires x86_64' >&2; exit 1; }

download() {
    curl -fsSL --proto '=https' --retry 2 --connect-timeout 15 --max-time 180 "$@"
}

latest=$(download --head --output /dev/null --write-out '%{url_effective}' "$releases/latest")
tag=${latest#"$releases/tag/"}
[[ $tag =~ ^v[0-9]+(\.[0-9]+)+-[0-9]+$ ]] || { echo "winc: invalid release tag: $tag" >&2; exit 1; }
version=${tag#v}
installed=$(pacman -Q -- "$package" 2>/dev/null || :)
if [[ -n $installed && $(vercmp "${installed#* }" "$version") -ge 0 ]]; then
    printf 'cctl: keeping %s\n' "$installed" >&2
else
    tmp=$(mktemp -d)
    trap 'rm -rf -- "$tmp"' EXIT
    cd "$tmp"
    file=$package-$version-x86_64.pkg.tar.zst
    base=$releases/download/$tag
    download "$base/SHA256SUMS" -o SHA256SUMS
    digest=$(awk -v file="$file" '$2 == file {print $1}' SHA256SUMS)
    [[ $digest =~ ^[0-9a-f]{64}$ ]] || { echo "winc: missing or invalid checksum for $file" >&2; exit 1; }
    download "$base/$file" -o "$file"
    printf '%s  %s\n' "$digest" "$file" | sha256sum -c -
    [[ $(pacman -Qp -- "$file") == "$package $version" ]] || { echo 'winc: unexpected package' >&2; exit 1; }
    sudo pacman -U --needed -- "$tmp/$file"
    [[ $(pacman -Q -- "$package") == "$package $version" ]]
fi
pacman -T -- winc
restore_record pacman pacman "$package"
