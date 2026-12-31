#!/usr/bin/env bash
# Run from the directory containing all three release archives and install.sh.
set -euo pipefail
version=${1:?expected version without v}
commit=${2:?expected source revision}
mkdir -p evidence
printf 'version=%s\ncommit=%s\n' "$version" "$commit" > evidence/source.txt
assets=(corvid-linux-x64.tar.gz corvid-linux-x64-cuda.tar.gz corvid-app-linux-x64.tar.gz)
for archive in "${assets[@]}"; do
    list=evidence/$archive.list
    tar -tzf "$archive" | sed 's|^\./||' | LC_ALL=C sort > "$list"
    case "$archive" in
        corvid-app-*)
            for file in corvid-app corvid-app.dll Assets/Icons/Svg/corvid.svg VERSION; do
                grep -Fxq "$file" "$list"
            done
            if grep -Eq '(^corvid-sandbox($|\.)|\.(pdb|dbg)$)' "$list"; then exit 1; fi
            member=./VERSION ;;
        *)
            printf '%s\n' LICENSE-APACHE LICENSE-MIT README.md VERSION corvid corvid-sandbox corvid-vault | diff -u - "$list"
            member=VERSION ;;
    esac
    actual=$(tar -xOzf "$archive" "$member")
    [[ $actual == "$version" ]] || { echo "$archive VERSION $actual, expected $version" >&2; exit 1; }
done
sha256sum "${assets[@]}" install.sh > SHA256SUMS
sha256sum -c SHA256SUMS
