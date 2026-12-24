#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
source Scripts/environment.zsh
[[ $# == 0 || ( $# == 1 && "$1" == --fast ) ]] || { echo '用法  zsh build.zsh [--fast]' >&2; exit 2; }
require_art
ensure_sparkle
trap '/bin/rm -rf "$sparkle"' EXIT

# Reuse the atlas only when all inputs to the baker are identical.
fingerprint=$(/usr/bin/shasum -a 256 "${motion[@]}" Tools/BakeMotion.swift "${assets[@]}" | /usr/bin/shasum -a 256)
if [[ "${1:-}" != --fast || ! -s .build/Gestures.cels || ! -f .build/atlas-inputs || "$(<.build/atlas-inputs)" != "$fingerprint" ]]; then
    "${swift[@]}" -O "${motion[@]}" Tools/BakeMotion.swift -o .build/BakeMotion
    .build/BakeMotion
    print -r -- "$fingerprint" > .build/atlas-inputs
fi
build_native
"${swift[@]}" -O -framework IOKit -framework CoreAudio -framework Carbon "${bridge[@]}" \
    "${motion[@]}" "${sparkle_flags[@]}" Sources/{App,Platform,Updates}/*.swift Tests/Desktop/*.swift \
    .build/{Hinge,Playback,SystemRead}.o -o ".build/$executable"

# Stage only known resources. A failed build leaves the last usable app intact.
stage=$(/usr/bin/mktemp -d .build/product.XXXXXXXX)
staged="$stage/$title.app"
mkdir -p "$staged/Contents/"{MacOS,Resources}
embed_sparkle "$staged"
cp "$info" "$staged/Contents/Info.plist"
cp ".build/$executable" "$staged/Contents/MacOS/"
cp "${assets[@]}" LICENSE ASSET-NOTICE.txt .build/Gestures.cels "$staged/Contents/Resources/"
/usr/bin/codesign --force --sign - --timestamp=none "$staged"
check_bundle "$staged"
if [[ -e "$product" ]]; then
    [[ ! -L "$product" && -f "$product/Contents/Info.plist" && \
       "$(/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$product/Contents/Info.plist")" == "$identifier" ]] \
        || { echo "已有其他文件占用 $product，停止替换。" >&2; exit 1; }
    mv "$product" "$stage/previous.app"
fi
if ! mv "$staged" "$product"; then
    [[ ! -d "$stage/previous.app" ]] || mv "$stage/previous.app" "$product"
    exit 1
fi
# The temporary directory contains only our previous build, if any.
/bin/rm -rf "$stage"
du -sh "$product"
