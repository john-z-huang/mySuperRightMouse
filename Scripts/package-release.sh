#!/bin/bash
set -euo pipefail

if [[ $# -gt 3 ]]; then
    printf '用法：/bin/bash Scripts/package-release.sh [Git 引用] [输出目录] [隐私词表]\n' >&2
    exit 2
fi

project_dir=$(cd -- "$(/usr/bin/dirname -- "$0")/.." && pwd -P)
ref=${1:-HEAD}
output_dir=${2:-"$project_dir/dist"}
private_terms=${3:-}
commit=$(/usr/bin/git -C "$project_dir" rev-parse --verify --end-of-options "${ref}^{commit}")

if [[ -n "$private_terms" && ! -f "$private_terms" ]]; then
    printf '找不到隐私词表。\n' >&2
    exit 2
fi

/bin/mkdir -p "$output_dir"
output_dir=$(cd -- "$output_dir" && pwd -P)
staging=$(/usr/bin/mktemp -d "$output_dir/.package-release.XXXXXX")
trap '/bin/rm -rf -- "$staging"' EXIT

/bin/mkdir "$staging/source"
/usr/bin/git -C "$project_dir" archive "$commit" | /usr/bin/tar -x -C "$staging/source"
printf '从 Git 提交 %s 构建 Xcode Release。\n' "$commit"
if ! /usr/bin/xcodebuild -project "$staging/source/mySuperRightMouse.xcodeproj" \
    -scheme mySuperRightMouse -configuration Release -destination "generic/platform=macOS" \
    -derivedDataPath "$staging/DerivedData" -archivePath "$staging/mySuperRightMouse.xcarchive" \
    archive > "$staging/xcodebuild.log" 2>&1; then
    /usr/bin/tail -n 80 "$staging/xcodebuild.log" >&2
    exit 1
fi

app="$staging/mySuperRightMouse.xcarchive/Products/Applications/mySuperRightMouse.app"
extension="$app/Contents/PlugIns/EmptyFileFinderMenu.appex"
version=$(/usr/bin/plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
minimum_system=$(/usr/bin/plutil -extract LSMinimumSystemVersion raw "$app/Contents/Info.plist")

for bundle in "$app" "$extension"; do
    signature=$(/usr/bin/codesign -dv --verbose=4 "$bundle" 2>&1)
    if [[ "$signature" != *"Signature=adhoc"* || "$signature" != *"TeamIdentifier=not set"* ]]; then
        printf '发布包需要使用本地签名，签名中不能包含开发团队身份。\n' >&2
        exit 1
    fi
    if [[ $(/usr/bin/plutil -extract CFBundleShortVersionString raw "$bundle/Contents/Info.plist") != "$version" ||
          $(/usr/bin/plutil -extract LSMinimumSystemVersion raw "$bundle/Contents/Info.plist") != "$minimum_system" ]]; then
        printf 'App 与 Finder 扩展的版本或最低系统版本不一致。\n' >&2
        exit 1
    fi
    executable=$(/usr/bin/plutil -extract CFBundleExecutable raw "$bundle/Contents/Info.plist")
    architectures=$(/usr/bin/lipo -archs "$bundle/Contents/MacOS/$executable")
    if [[ " $architectures " != *" arm64 "* || " $architectures " != *" x86_64 "* ]]; then
        printf 'App 和 Finder 扩展必须同时支持 Apple 芯片和 Intel。\n' >&2
        exit 1
    fi
done

name="mySuperRightMouse-v${version}-macOS.zip"
set -- "$app" "$staging/source/Documentation/使用说明.md" "$staging/$name"
if [[ -n "$private_terms" ]]; then
    set -- "$@" --private-terms "$private_terms"
fi
/usr/bin/python3 "$project_dir/Scripts/package-and-audit.py" "$@"

/bin/mkdir "$staging/verify"
/usr/bin/ditto -x -k "$staging/$name" "$staging/verify"
/usr/bin/diff -qr "$app" "$staging/verify/mySuperRightMouse.app"
/usr/bin/codesign --verify --deep --strict "$staging/verify/mySuperRightMouse.app"
/bin/mv -f "$staging/$name" "$output_dir/$name"

cd -- "$output_dir"
/usr/bin/shasum -a 256 "$name"
