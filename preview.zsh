#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
source Scripts/environment.zsh
require_art
for tool in ffmpeg ffprobe; do
    command -v "$tool" > /dev/null || { echo "视频导出需要 $tool。" >&2; exit 1; }
done
frames=(ffmpeg -v error -hide_banner -y -f rawvideo -pix_fmt bgra)
encode=(-an -vf scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p
     -c:v libx264 -preset fast -crf 16 -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart)
if [[ "${1:-}" == --fold ]]; then
    movie="dist/NaiwaPet-fold.mp4"
    "${swift[@]}" -O "${motion[@]}" Tests/FoldCheck.swift -o .build/FoldClip
    .build/FoldClip --clip | "${frames[@]}" -s 800x600 -framerate 48 -i - "${encode[@]}" "$movie"
elif [[ $# == 0 ]]; then
    movie="dist/NaiwaPet-demo.mp4"
    "${swift[@]}" -O "${motion[@]}" Tools/Showcase.swift -o .build/Showcase
    .build/Showcase --contacts
    .build/Showcase --sample
    .build/Showcase | "${frames[@]}" -s 1280x800 -framerate 30 -i - \
        -f ffmetadata -i Tools/Chapters.txt -map 0:v -map_metadata 1 -map_chapters 1 "${encode[@]}" "$movie"
else
    echo '用法  zsh preview.zsh [--fold]' >&2
    exit 2
fi
ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,nb_frames,duration,pix_fmt,r_frame_rate:format_tags=title -of default=nw=1 "$movie"
ffmpeg -hide_banner -v error -xerror -i "$movie" -map 0:v -f null -
echo "PASS $movie"
