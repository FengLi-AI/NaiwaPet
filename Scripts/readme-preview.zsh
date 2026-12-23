#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
[[ -s dist/NaiwaPet-demo.mp4 ]] || /bin/zsh preview.zsh
mkdir -p docs/media
# Make a short, silent loop from the native rendering demo. No screen recording.
ffmpeg -v error -hide_banner -y -i dist/NaiwaPet-demo.mp4 -filter_complex \
"[0:v]select='between(n,0,80)+between(n,385,457)+between(n,530,604)+between(n,626,681)',setpts=N/(30*TB),fps=12,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=full[pal];[b][pal]paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle[out]" \
  -map '[out]' -loop 0 -an -map_metadata -1 docs/media/preview.gif
ffprobe -v error -show_entries stream=width,height,duration,nb_frames docs/media/preview.gif
