#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
source Scripts/environment.zsh
if [[ $# == 0 ]]; then
    /bin/zsh build.zsh --fast
elif [[ $# != 1 || "$1" != --built ]]; then
    echo '用法  zsh verify.zsh [--built]' >&2
    exit 2
fi
check_bundle "$product"
for check in Checks FoldCheck BehaviorChecks ExpressionChecks PaintedFaceChecks MediaProof SignalChecks LampProof; do
    extras=()
    case "$check" in
        MediaProof) extras=(-framework Carbon -framework CoreAudio "${bridge[@]}" .build/Playback.o Sources/Platform/MediaMonitor.swift) ;;
        SignalChecks) extras=(-framework IOKit -framework CoreAudio "${bridge[@]}" .build/SystemRead.o Sources/Platform/SystemSignals.swift) ;;
    esac
    "${swift[@]}" "${motion[@]}" "${extras[@]}" "Tests/$check.swift" -o ".build/$check"
    ".build/$check"
done
echo 'PASS signature, architecture, embedded artwork and motion atlas'
