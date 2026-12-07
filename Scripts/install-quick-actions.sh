#!/bin/bash
set -euo pipefail

bundle_folder=$1
services="$HOME/Library/Services"
workflows=(
    '新建空白 .txt.workflow'
    '新建空白 .md.workflow'
    '新建空白 .csv.workflow'
    '新建空白 .json.workflow'
    '新建空白 .yaml.workflow'
    '新建空白文件（自定义）.workflow'
)

for name in "${workflows[@]}"; do
    source="$bundle_folder/$name"
    target="$services/$name"
    /usr/bin/plutil -lint "$source/Contents/Info.plist" "$source/Contents/document.wflow" >/dev/null
    if [[ -e "$target" || -L "$target" ]]; then
        if [[ -L "$target" ]] || ! /usr/bin/diff -qr "$source" "$target" >/dev/null; then
            printf '已存在同名且内容不同的快速操作：%s\n' "$target" >&2
            exit 1
        fi
    fi
done

/bin/mkdir -p "$services"
staging=$(/usr/bin/mktemp -d "$services/.finder-empty-file.XXXXXX")
trap '/bin/rm -rf -- "$staging"' EXIT

for name in "${workflows[@]}"; do
    if [[ ! -e "$services/$name" ]]; then
        /bin/cp -R "$bundle_folder/$name" "$staging/"
    fi
done

for name in "${workflows[@]}"; do
    if [[ -d "$staging/$name" ]]; then
        /bin/mv -n "$staging/$name" "$services/"
    fi
    /usr/bin/diff -qr "$bundle_folder/$name" "$services/$name" >/dev/null
    printf '可用：%s\n' "${name%.workflow}"
done

/System/Library/CoreServices/pbs -update
