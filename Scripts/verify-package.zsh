#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
source Scripts/environment.zsh
check_bundle "$product"
(cd dist && /usr/bin/shasum -a 256 -c SHA256SUMS.txt)
dmg="dist/$archive.dmg"
pkg="dist/$archive.pkg"
stage=$(/usr/bin/mktemp -d "$PWD/.build/verify.XXXXXXXX")
mountpoint="$stage/volume"
mounted=0
cleanup() {
    if (( mounted )); then
        /usr/bin/hdiutil detach -quiet "$mountpoint" || return 1
    fi
    /bin/rm -rf "$stage"
}
trap cleanup EXIT
/usr/sbin/pkgutil --expand-full "$pkg" "$stage/unpacked"
payload="$stage/unpacked/NaiwaPet.pkg"
xml="$stage/unpacked/Distribution"
[[ -s "$stage/unpacked/Resources/Welcome.html" && -s "$stage/unpacked/Resources/Conclusion.html" ]]
[[ ! -e "$payload/Scripts" ]]
[[ "$(/usr/bin/xmllint --xpath 'string(/pkg-info/@install-location)' "$payload/PackageInfo")" == /Applications ]]
[[ "$(/usr/bin/xmllint --xpath 'string(/pkg-info/@identifier)' "$payload/PackageInfo")" == "$identifier.pkg" ]]
[[ "$(/usr/bin/xmllint --xpath 'string(/pkg-info/@version)' "$payload/PackageInfo")" == "$version" ]]
[[ "$(/usr/bin/xmllint --xpath 'string(//options/@hostArchitectures)' "$xml")" == arm64 ]]
[[ "$(/usr/bin/xmllint --xpath 'string(//os-version/@min)' "$xml")" == "$minimum" ]]
[[ "$(/usr/bin/xmllint --xpath 'count(//relocate/bundle)' "$payload/PackageInfo")" == 0 ]]
payloadFiles=("$payload"/Payload/*(DN))
[[ "${#payloadFiles[@]}" == 1 ]]
check_bundle "$payload/Payload/$title.app"
/usr/bin/diff --no-dereference -qr "$product" "$payload/Payload/$title.app"
echo 'PASS PKG platform, destination, app-only payload, no scripts and identical files'
/usr/bin/hdiutil verify "$dmg"
mkdir -p "$mountpoint"
/usr/bin/hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mountpoint" "$dmg"
mounted=1
[[ "$(/usr/bin/readlink "$mountpoint/Applications")" == /Applications ]]
/usr/bin/cmp Packaging/安装说明.txt "$mountpoint/安装说明.txt"
/usr/bin/ditto --norsrc --noextattr "$mountpoint/$title.app" "$stage/Applications/$title.app"
check_bundle "$stage/Applications/$title.app"
/usr/bin/diff --no-dereference -qr "$product" "$stage/Applications/$title.app"
echo 'PASS DMG link, instructions and app copied from the read-only image'
if [[ "${1:-}" == --desktop ]]; then
    "$stage/Applications/$title.app/Contents/MacOS/$executable" --test-desktop --interaction-test
    "$payload/Payload/$title.app/Contents/MacOS/$executable" --test-desktop --gesture-test
fi
