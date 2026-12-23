#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
source Scripts/environment.zsh
if [[ $# == 0 ]]; then
    /bin/zsh build.zsh
    /bin/zsh verify.zsh --built
elif [[ $# != 1 || "$1" != --built ]]; then
    echo '用法  zsh package.zsh [--built]' >&2
    exit 2
fi
check_bundle "$product"
stage=$(/usr/bin/mktemp -d "$PWD/.build/installer.XXXXXXXX")
trap '/bin/rm -rf "$stage"' EXIT
mkdir -p "$stage"/{root,disk,resources,packages}
# Never use dist as a payload root. Only the self-contained app belongs in /Applications.
/usr/bin/ditto --norsrc --noextattr "$product" "$stage/root/$title.app"
/usr/bin/pkgbuild --analyze --root "$stage/root" "$stage/components.plist"
/usr/bin/plutil -replace 0.BundleIsRelocatable -bool NO "$stage/components.plist"
/usr/bin/plutil -replace 0.BundleIsVersionChecked -bool YES "$stage/components.plist"
/usr/bin/plutil -replace 0.BundleOverwriteAction -string upgrade "$stage/components.plist"
/usr/bin/pkgbuild --root "$stage/root" --install-location /Applications \
    --component-plist "$stage/components.plist" --ownership recommended \
    --identifier "$identifier.pkg" --version "$version" "$stage/packages/NaiwaPet.pkg"
cp Packaging/{Welcome,Conclusion}.html "$stage/resources/"
cat > "$stage/Distribution.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
  <title>$title $version</title>
  <options customize="never" require-scripts="false" hostArchitectures="arm64"/>
  <domains enable_localSystem="true" enable_currentUserHome="false" enable_anywhere="false"/>
  <welcome file="Welcome.html" mime-type="text/html"/>
  <conclusion file="Conclusion.html" mime-type="text/html"/>
  <volume-check><allowed-os-versions><os-version min="$minimum"/></allowed-os-versions></volume-check>
  <choices-outline><line choice="app"/></choices-outline>
  <choice id="app" visible="false" title="$title">
    <pkg-ref id="$identifier.pkg"/>
  </choice>
  <pkg-ref id="$identifier.pkg" version="$version" onConclusion="none">NaiwaPet.pkg</pkg-ref>
  <pkg-ref id="$identifier.pkg"><must-close><app id="$identifier"/></must-close></pkg-ref>
</installer-gui-script>
XML
/usr/bin/xmllint --noout "$stage/Distribution.xml"
/usr/bin/productbuild --distribution "$stage/Distribution.xml" \
    --resources "$stage/resources" --package-path "$stage/packages" "$stage/$archive.pkg"

# A Finder drag install has no installation scripts or administrator helper.
/usr/bin/ditto --norsrc --noextattr "$product" "$stage/disk/$title.app"
ln -s /Applications "$stage/disk/Applications"
cp Packaging/安装说明.txt "$stage/disk/"
/usr/bin/hdiutil create -srcfolder "$stage/disk" -volname "$title" \
    -fs HFS+ -format UDZO -imagekey zlib-level=9 -nospotlight "$stage/$archive.dmg"
/usr/bin/hdiutil verify "$stage/$archive.dmg"
mv "$stage/$archive.dmg" "$stage/$archive.pkg" dist/
(
    cd dist
    /usr/bin/shasum -a 256 "$archive.dmg" "$archive.pkg" > SHA256SUMS.txt
    /usr/bin/shasum -a 256 -c SHA256SUMS.txt
)
echo "完成   dist/$archive.dmg   dist/$archive.pkg"
