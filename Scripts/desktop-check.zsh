#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
source Scripts/environment.zsh
[[ -x "$product/Contents/MacOS/$executable" ]] || /bin/zsh build.zsh
case "${1:-}" in
    --screens)
        "${swift[@]}" -parse-as-library Tests/ScreenCheck.swift -o .build/ScreenCheck
        .build/ScreenCheck ;;
    --session)
        "$product/Contents/MacOS/$executable" --test-desktop --save-session
        "$product/Contents/MacOS/$executable" --test-desktop --restore-session ;;
    --interaction-test|--gesture-test|--soak|--measure|'')
        "$product/Contents/MacOS/$executable" --test-desktop "$@" ;;
    *) echo '用法  zsh Scripts/desktop-check.zsh [--interaction-test|--gesture-test|--screens|--session|--measure|--soak]' >&2; exit 2 ;;
esac
