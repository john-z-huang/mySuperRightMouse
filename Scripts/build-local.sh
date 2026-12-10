#!/bin/bash
set -euo pipefail

script_dir=$(cd "$(/usr/bin/dirname "${BASH_SOURCE[0]}")" && pwd -P)
project_dir=$(cd "$script_dir/.." && pwd -P)
architecture=$(/usr/bin/uname -m)

printf '正在为 %s 构建本机 Release App。\n' "$architecture"
exec /usr/bin/xcodebuild \
    -project "$project_dir/mySuperRightMouse.xcodeproj" \
    -scheme mySuperRightMouse \
    -configuration Release \
    -destination 'generic/platform=macOS' \
    -derivedDataPath "$project_dir/DerivedData" \
    ONLY_ACTIVE_ARCH=YES "ARCHS=$architecture" SDK_STAT_CACHE_ENABLE=NO \
    build
