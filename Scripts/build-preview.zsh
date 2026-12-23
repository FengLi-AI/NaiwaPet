#!/bin/zsh
# Reuse the same finger atlas and resources as the main app.
set -euo pipefail
cd "${0:A:h:h}"
source Scripts/environment.zsh
if [[ $# == 0 ]]; then
    /bin/zsh build.zsh --fast
elif [[ $# != 1 || "$1" != --built ]]; then
    echo '用法  zsh Scripts/build-preview.zsh [--built]' >&2
    exit 2
fi
check_bundle "$product"
name=奶蛙动作预览
binary=NaiwaPreview
viewer="dist/$name.app"
stage=$(/usr/bin/mktemp -d .build/viewer.XXXXXXXX)
staged="$stage/$name.app"
mkdir -p "$staged/Contents/"{Resources,MacOS}
"${swift[@]}" -O "${motion[@]}" Sources/App/{CompanionView,Trial}.swift Tools/ExpressionPreview.swift \
    -o "$staged/Contents/MacOS/$binary"
cp -R "$product/Contents/Resources/." "$staged/Contents/Resources/"
plist="$staged/Contents/Info.plist"
cp "$info" "$plist"
/usr/bin/plutil -replace CFBundleIdentifier -string "$identifier.Preview.Natural" "$plist"
/usr/bin/plutil -replace CFBundleExecutable -string "$binary" "$plist"
/usr/bin/plutil -replace CFBundleName -string "$name" "$plist"
/usr/bin/plutil -replace CFBundleDisplayName -string "$name" "$plist"
for field in NSAppleEventsUsageDescription NSInputMonitoringUsageDescription LSUIElement; do
    /usr/bin/plutil -remove "$field" "$plist"
done
/usr/bin/plutil -lint "$plist"
/usr/bin/codesign --force --sign - --timestamp=none "$staged"
/usr/bin/codesign --verify --strict --deep "$staged"
if [[ -e "$viewer" ]]; then
    [[ ! -L "$viewer" && -f "$viewer/Contents/Info.plist" &&
       "$(/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$viewer/Contents/Info.plist")" == "$identifier.Preview.Natural" ]] \
        || { echo "已有其他文件占用 $viewer，停止替换。" >&2; exit 1; }
    mv "$viewer" "$stage/previous.app"
fi
if ! mv "$staged" "$viewer"; then
    [[ ! -d "$stage/previous.app" ]] || mv "$stage/previous.app" "$viewer"
    exit 1
fi
/bin/rm -rf "$stage"
du -sh "$viewer"
