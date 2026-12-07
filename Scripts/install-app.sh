#!/bin/bash
set -euo pipefail

package=$1
applications='/Applications'
info="$package/Contents/Info.plist"
name=$(/usr/bin/plutil -extract CFBundleName raw "$info")
bundle_id=$(/usr/bin/plutil -extract CFBundleIdentifier raw "$info")
app="$applications/$name.app"
extension="$app/Contents/PlugIns/EmptyFileFinderMenu.appex"
identifier=$(/usr/bin/plutil -extract CFBundleIdentifier raw "$package/Contents/PlugIns/EmptyFileFinderMenu.appex/Contents/Info.plist")
registration='/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister'
requests="$HOME/Library/Application Support/FinderEmptyFile/Requests"

register_app() {
    "$registration" -f "$1" &&
        /usr/bin/pluginkit -a "$1/Contents/PlugIns/EmptyFileFinderMenu.appex" &&
        /usr/bin/pluginkit -e use -i "$identifier"
}

/usr/bin/codesign --verify --deep --strict "$package"
previous=''
for candidate in "$applications"/*.app; do
    [[ ! -L "$candidate" && -f "$candidate/Contents/Info.plist" ]] || continue
    if [[ $(/usr/bin/plutil -extract CFBundleIdentifier raw "$candidate/Contents/Info.plist" 2>/dev/null) == "$bundle_id" ]]; then
        if [[ -n "$previous" ]]; then
            printf '发现多份已安装的 %s，请先确认要升级的版本。\n' "$name" >&2
            exit 1
        fi
        previous="$candidate"
    fi
done
if [[ ( -e "$app" || -L "$app" ) && "$previous" != "$app" ]]; then
    printf '应用程序文件夹内已有同名应用：%s\n' "$app" >&2
    exit 1
fi

/bin/mkdir -p -m 700 "$requests"
if [[ "$previous" != "$app" ]] || ! /usr/bin/diff -qr "$package" "$app" >/dev/null; then
    stage=$(/usr/bin/mktemp -d "$applications/.${name}.XXXXXX")
    staged_app="$stage/$name.app"
    backup=''
    installed_new=0
    rollback_on_failure() {
        local status=$?
        trap - EXIT
        if [[ $status -ne 0 ]]; then
            if [[ $installed_new == 1 ]]; then
                /usr/bin/pluginkit -r "$extension" || true
                /bin/mv "$app" "$stage/failed-build.bundle-backup" || true
            fi
            if [[ -n "$backup" && -d "$backup" ]]; then
                /bin/mv "$backup" "$previous" || true
            fi
            if [[ -n "$previous" && -d "$previous" ]]; then
                register_app "$previous" || true
            fi
        fi
        /bin/rmdir "$stage" 2>/dev/null || true
        exit "$status"
    }
    trap rollback_on_failure EXIT

    /usr/bin/ditto "$package" "$staged_app"
    /usr/bin/codesign --verify --deep --strict "$staged_app"
    if [[ -n "$previous" ]]; then
        /usr/bin/codesign --verify --deep --strict "$previous"
        backup_dir=$(/usr/bin/mktemp -d "$(/usr/bin/dirname "$package")/previous-install.XXXXXX")
        /usr/bin/pluginkit -r "$previous/Contents/PlugIns/EmptyFileFinderMenu.appex"
        "$registration" -u "$previous"
        backup="$backup_dir/previous-version.bundle-backup"
        /bin/mv "$previous" "$backup"
    fi
    /bin/mv "$staged_app" "$app"
    installed_new=1
fi

register_app "$app"
/usr/bin/pluginkit -m -A -D -v -i "$identifier" | /usr/bin/awk -v extension="$extension" '
    $1 == "+" && index($0, extension) { print; found = 1 }
    END { exit !found }
'
