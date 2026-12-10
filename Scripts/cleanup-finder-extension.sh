#!/bin/bash
set -euo pipefail

identifier='local.finder-empty-file.menu.extension'
installed='/Applications/mySuperRightMouse.app/Contents/PlugIns/EmptyFileFinderMenu.appex'

usage() {
    printf '用法：%s --list | --remove 旧扩展的绝对路径\n' "$0" >&2
}

is_registered() {
    local path=$1 records=$2 line
    while IFS= read -r line; do
        if [[ $line == *$'\t'"$path" ]]; then
            return 0
        fi
    done <<< "$records"
    return 1
}

if [[ $# -eq 1 && $1 == '--list' ]]; then
    exec /usr/bin/pluginkit -m -A -D -v -i "$identifier"
fi

if [[ $# -ne 2 || $1 != '--remove' ]]; then
    usage
    exit 2
fi

extension=$2
case "$extension" in
    /*/EmptyFileFinderMenu.appex) ;;
    *) printf '请提供 --list 输出中的完整 .appex 绝对路径。\n' >&2; exit 2 ;;
esac

if [[ -e $installed ]]; then
    if [[ $extension == "$installed" ]] || [[ -e $extension && $extension -ef $installed ]]; then
        printf '拒绝注销当前安装在 /Applications 的扩展。\n' >&2
        exit 2
    fi
fi

records=$(/usr/bin/pluginkit -m -A -D -v -i "$identifier")
if ! is_registered "$extension" "$records"; then
    printf '未找到此扩展的注册记录：%s\n' "$extension" >&2
    exit 1
fi

/usr/bin/pluginkit -r "$extension"
records=$(/usr/bin/pluginkit -m -A -D -v -i "$identifier")
if is_registered "$extension" "$records"; then
    printf '注销后仍可见此记录，请稍后重新检查：%s\n' "$extension" >&2
    exit 1
fi

printf '已注销旧扩展注册记录：%s\n' "$extension"
printf '%s\n' "$records"
