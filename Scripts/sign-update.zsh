#!/bin/zsh
# Release maintainers only. Ordinary local builds never need the signing key.
set -euo pipefail
cd "${0:A:h:h}"
source Scripts/environment.zsh
source Scripts/appcast.zsh
[[ $# == 1 && -n "$1" ]] || { echo '用法  zsh Scripts/sign-update.zsh "一句新版说明"' >&2; exit 2; }
check_bundle "$product"
(cd dist; /usr/bin/shasum -a 256 -c SHA256SUMS.txt)
[[ "$version" =~ '^[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}$' ]]
build=$(plist_value CFBundleVersion)
[[ "$build" == <1-> ]]
base_url=https://github.com/FengLi-AI/NaiwaPet/releases
[[ "$(plist_value SUFeedURL)" == "$base_url/latest/download/appcast.xml" ]]
ensure_sparkle
trap '/bin/rm -rf "$sparkle"' EXIT
account="$identifier.updates"
[[ "$("$sparkle/bin/generate_keys" --account "$account" -p)" == "$(plist_value SUPublicEDKey)" ]] || {
    echo "钥匙串中的 $account 与应用内的公钥不匹配，已停止签名。" >&2
    exit 1
}
sign_update=("$sparkle/bin/sign_update" --account "$account")
write_appcast "$sparkle/appcast.xml" "dist/$archive.dmg" "$identifier" "$version" "$build" "$minimum" "$base_url" "$1"
mv "$sparkle/appcast.xml" dist/appcast.xml
echo "PASS 已验证 $archive.dmg 与 appcast.xml 的更新签名"
