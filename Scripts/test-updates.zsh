#!/bin/zsh
# Real Sparkle install + relaunch, using a disposable app, defaults domain,
# localhost server and short-lived test signing key. No production credentials.
set -euo pipefail
cd "${0:A:h:h}"
source Scripts/environment.zsh
source Scripts/appcast.zsh
ensure_sparkle
# The relaunched disposable host must not ask for Documents or Desktop access
# when the project happens to live inside one of those protected directories.
stage=$(/usr/bin/mktemp -d -t NaiwaUpgrade)
stage=${stage:A}
bundle="local.NaiwaUpdateProbe.$(/usr/bin/uuidgen)"
server=""
cleanup() {
    if [[ -n "$server" ]]; then kill "$server" 2>/dev/null || true; fi
    /usr/bin/defaults delete "$bundle" >/dev/null 2>&1 || true
    for result in "$stage"/*.png(N) "$stage"/requests(N); do cp "$result" .build/Tests/Updates/; done
    /bin/rm -rf "$sparkle" "$stage"
}
trap cleanup EXIT
test_app="$stage/UpdateProbe.app"
binary="$test_app/Contents/MacOS/UpdateProbe"
plist="$test_app/Contents/Info.plist"
mkdir -p "${binary:h}" "$stage/disk" .build/Tests/Updates
embed_sparkle "$test_app"
"${swift[@]}" -DUPDATER_TEST "${sparkle_flags[@]}" Sources/Updates/*.swift \
    Tests/Updater/Probe.swift -o "$binary"
public=$(umask 077; "$binary" --make-key "$stage/test.key")
/usr/bin/python3 Tests/Updater/Server.py "$stage" &
server=$!
for n in {1..100}; do [[ -s "$stage/port" ]] && break; sleep 0.05; done
base="http://127.0.0.1:$(<"$stage/port")"
cp "$info" "$plist"
pl() { /usr/bin/plutil "$@" "$plist"; }
pl -replace CFBundleIdentifier -string "$bundle"
pl -replace CFBundleName -string UpdateProbe
pl -replace CFBundleDisplayName -string UpdateProbe
pl -replace CFBundleExecutable -string UpdateProbe
pl -replace SUPublicEDKey -string "$public"
pl -replace SUFeedURL -string "$base/appcast.xml"
pl -insert FixtureURL -string "$base"
pl -insert NSAppTransportSecurity -dictionary
pl -insert NSAppTransportSecurity.NSAllowsLocalNetworking -bool YES
pl -replace CFBundleShortVersionString -string 0.7.0
pl -replace CFBundleVersion -string 9
cp Assets/NaiwaPet.icns "$test_app/Contents/Resources/"
/usr/bin/codesign --force -s - "$test_app"
/usr/bin/ditto --norsrc --noextattr "$test_app" "$stage/disk/UpdateProbe.app"
/usr/bin/plutil -replace CFBundleShortVersionString -string 0.7.1 "$stage/disk/UpdateProbe.app/Contents/Info.plist"
/usr/bin/plutil -replace CFBundleVersion -string 11 "$stage/disk/UpdateProbe.app/Contents/Info.plist"
/usr/bin/codesign --force -s - "$stage/disk/UpdateProbe.app"
ln -s /Applications "$stage/disk/Applications"
image="$stage/NaiwaPet-0.7.1-macos-arm64.dmg"
/usr/bin/hdiutil create -quiet -srcfolder "$stage/disk" -volname UpdateProbe -fs HFS+ -format UDZO -nospotlight "$image"
sign_update=("$sparkle/bin/sign_update" --ed-key-file "$stage/test.key")
notes="新增应用内检查更新。试试 Q & P，看看奶蛙换手。"
write_appcast "$stage/offer.xml" "$image" "$bundle" 0.7.1 11 14.0 "$base" "$notes"
write_appcast "$stage/other.xml" "$image" "$bundle.Other" 0.7.1 11 14.0 "$base" "$notes"
write_appcast "$stage/elsewhere.xml" "$image" "$bundle" 0.7.1 11 14.0 "$base/other" "$notes"
write_appcast "$stage/current.xml" "$image" "$bundle" 0.7.0 9 14.0 "$base" "$notes"
: > "$stage/requests"
for scenario in disabled disabled-again recent scheduled disable-during-offer background-error background-current automatic current \
                offline cancel-check bad-feed bad-id bad-url dismiss skip skip-again \
                cancel-download broken-download bad-archive install; do
    print -rn -- "$scenario" > "$stage/case"
    : > "$stage/result"
    "$binary"
    # The original process exits before the new application is launched.
    # Launch Services can take longer on a cold relaunch. Record which build
    # reached disk to distinguish an install failure from a launch timeout.
    for n in {1..600}; do
        [[ -s "$stage/result" ]] && break
        if (( n % 100 == 0 )); then
            echo "Waiting for $scenario result, installed build $(/usr/bin/plutil -extract CFBundleVersion raw -o - "$plist")"
        fi
        sleep 0.1
    done
    [[ "$(<"$stage/result")" == OK ]] || { echo "FAIL $scenario $(<"$stage/result")"; exit 1; }
    if [[ "$scenario" != install ]]; then
        [[ "$(/usr/bin/plutil -extract CFBundleVersion raw -o - "$plist")" == 9 ]]
    else
        [[ "$(/usr/bin/plutil -extract CFBundleVersion raw -o - "$plist")" == 11 ]]
    fi
    /usr/bin/codesign --verify --deep --strict "$test_app"
    echo "PASS $scenario"
done
/usr/bin/awk '
/^disabled/ || /^recent/ || /\?/ || /\/other\// { exit 1 }
$2=="/appcast.xml" { feeds[$1]++; if ($3!="NaiwaPet/0.7.0") exit 1 }
/\/download\// {
    if ($1 !~ /^(cancel-download|broken-download|bad-archive|install)$/) exit 1
    attempts[$1]++
}
END {
    if (attempts["install"]!=1 || !attempts["bad-archive"] || !attempts["broken-download"] ||
        !attempts["cancel-download"] || !feeds["automatic"] || !feeds["skip-again"] ||
        !feeds["scheduled"] || !feeds["background-current"] || !feeds["background-error"]) exit 1
}' "$stage/requests"
echo 'PASS no early download, automatic reminders, signed DMG, single-click restart and saved preferences'
