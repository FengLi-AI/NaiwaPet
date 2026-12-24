# Source from the project root. Never run downloaded tools before checking the
# pinned release archive, including on an offline rebuild from the cache.
sparkle_version=2.11.1
sparkle_hash=d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98
sparkle_flags=(-framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks')

ensure_sparkle() {
    local cache="$PWD/.build/Dependencies"
    local name="Sparkle-$sparkle_version.tar.xz"
    local url="https://github.com/sparkle-project/Sparkle/releases/download/$sparkle_version/$name"
    mkdir -p "$cache"
    if [[ ! -f "$cache/$name" ]]; then
        local download=$(/usr/bin/mktemp "$cache/download.XXXXXXXX")
        /usr/bin/curl -q -fLsS --proto '=https' --proto-redir '=https' --retry 3 \
            --connect-timeout 15 --max-time 180 "$url" -o "$download"
        print -r -- "$sparkle_hash  $download" | /usr/bin/shasum -a 256 -c -
        mv "$download" "$cache/$name"
    fi
    (cd "$cache"; print -r -- "$sparkle_hash  $name" | /usr/bin/shasum -a 256 -c -)
    sparkle=$(/usr/bin/mktemp -d "$cache/Sparkle.XXXXXXXX")
    /usr/bin/tar -xJf "$cache/$name" -C "$sparkle" Sparkle.framework bin LICENSE
    /usr/bin/codesign --verify --strict --deep "$sparkle/Sparkle.framework"
    sparkle_flags+=(-F "$sparkle")
}

embed_sparkle() {
    local contents="$1/Contents"
    mkdir -p "$contents/"{Frameworks,Resources}
    /usr/bin/ditto --norsrc --noextattr "$sparkle/Sparkle.framework" "$contents/Frameworks/Sparkle.framework"
    cp "$sparkle/LICENSE" "$contents/Resources/Sparkle-LICENSE.txt"
}
