# Common format used by both release signing and the local upgrade fixture.
# Caller supplies a sign_update command array. Keys never enter this function.
write_appcast() {
    local output="$1" image="$2" bundle_id="$3" display="$4" build="$5"
    local min_os="$6" base_url="$7" note="$8"
    local signature size escaped
    signature=$("${sign_update[@]}" -p "$image")
    "${sign_update[@]}" --verify "$image" "$signature"
    size=$(/usr/bin/stat -f %z "$image")
    escaped=$(print -rn -- "$note" | /usr/bin/sed -e 's/\&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')
    cat > "$output" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>奶蛙桌宠</title>
    <sparkle:bundleIdentifier>$bundle_id</sparkle:bundleIdentifier>
    <item>
      <title>奶蛙桌宠 $display</title>
      <sparkle:version>$build</sparkle:version>
      <sparkle:shortVersionString>$display</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$min_os</sparkle:minimumSystemVersion>
      <description sparkle:format="plain-text">$escaped</description>
      <enclosure url="$base_url/download/v$display/${image:t}" length="$size"
                 type="application/octet-stream" sparkle:edSignature="$signature"/>
    </item>
  </channel>
</rss>
XML
    /usr/bin/xmllint --noout "$output"
    "${sign_update[@]}" -p "$output" >/dev/null
    "${sign_update[@]}" --verify "$output"
    /usr/bin/xmllint --noout "$output"
}
