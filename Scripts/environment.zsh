# Shared by the command-line build, checks, examples and installer.
# Resolve paths at the script entry point before sourcing this file.
set -euo pipefail
export COPYFILE_DISABLE=1
source Scripts/sparkle.zsh
mkdir -p .build/{ModuleCache,Tests} dist
info=Packaging/Info.plist
plist_value() { /usr/bin/plutil -extract "$1" raw -o - "$info"; }
title=$(plist_value CFBundleName)
executable=$(plist_value CFBundleExecutable)
version=$(plist_value CFBundleShortVersionString)
minimum=$(plist_value LSMinimumSystemVersion)
identifier=$(plist_value CFBundleIdentifier)
product="dist/$title.app"
archive="NaiwaPet-$version-macos-arm64"
target="arm64-apple-macosx$minimum"
swift=(/usr/bin/xcrun swiftc -swift-version 5 -target "$target" -module-cache-path .build/ModuleCache
    -framework AppKit -framework CoreGraphics -framework ImageIO -framework QuartzCore)
motion=(Sources/Motion/*.swift)
bridge=(-import-objc-header Sources/Platform/Hinge.h)
assets=(Assets/{Master,Silhouette,Blink,FaceStill,FaceChuckle,FaceMelody,FaceTension,FaceGlance,FaceSnap,Deck,Free,Clear,Ear,Chin,Cover,Folded,TurnShoulders,TurnArc,BellyLaugh,LaughBeats,LaughArc}.png Assets/NaiwaPet.icns)

require_art() {
    local file
    for file in "${assets[@]}"; do
        if [[ ! -s "$file" ]]; then
            echo "缺少绘图资源 $file，请先查看 docs/ARTWORK.md。" >&2
            return 1
        fi
    done
}

build_native() {
    local f
    for f in Hinge SystemRead Playback; do
        /usr/bin/xcrun clang -target "$target" -Wall -O2 -c "Sources/Platform/$f.c" -o ".build/$f.o"
    done
}

check_bundle() {
    local bundle="$1" file
    /usr/bin/plutil -lint "$bundle/Contents/Info.plist"
    /usr/bin/codesign --verify --strict --deep --verbose=2 "$bundle"
    /usr/bin/cmp "$info" "$bundle/Contents/Info.plist"
    [[ $(/usr/bin/lipo -archs "$bundle/Contents/MacOS/$executable") == arm64 ]]
    [[ -s "$bundle/Contents/Resources/Sparkle-LICENSE.txt" ]]
    [[ $(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - \
        "$bundle/Contents/Frameworks/Sparkle.framework/Resources/Info.plist") == "$sparkle_version" ]]
    for file in "${assets[@]}" LICENSE ASSET-NOTICE.txt .build/Gestures.cels; do
        /usr/bin/cmp "$file" "$bundle/Contents/Resources/${file:t}"
    done
}
