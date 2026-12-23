#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
source Scripts/environment.zsh
[[ -f dist/NaiwaPet-demo.mp4 ]] || /bin/zsh preview.zsh
build_native
ffmpeg -hide_banner -v error -y -f lavfi -i anullsrc=sample_rate=44100:channel_layout=stereo -t 6.25 .build/Tests/silence.wav
ffmpeg -hide_banner -v error -y -i dist/NaiwaPet-demo.mp4 -f lavfi -i anullsrc=sample_rate=44100:channel_layout=stereo \
    -map 0:v:0 -map 1:a:0 -c:v copy -c:a aac -t 50 -movflags +faststart .build/Tests/奶蛙桌宠静音测试.mp4
for name in MediaProof SessionCheck; do
    "${swift[@]}" "${motion[@]}" -framework AVFoundation -framework Carbon -framework CoreAudio \
        "${bridge[@]}" .build/Playback.o Sources/Platform/MediaMonitor.swift "Tests/$name.swift" -o ".build/$name"
done
.build/MediaProof --audio
.build/SessionCheck
