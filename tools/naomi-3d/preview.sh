#!/usr/bin/env bash
# Use exactly one six-second loop from the two synchronized Blender passes.
set -euo pipefail
cd "${1:?Укажите каталог с кадрами idle и spin}"
for pass in idle spin; do
    for ((i=0; i<180; i++)); do
        printf -v frame '%s/%04d.png' "$pass" "$i"
        [[ -s "$frame" ]] || { echo "Отсутствует кадр $frame" >&2; exit 1; }
    done
done
ffmpeg -v error -xerror -y -framerate 30 -i idle/%04d.png -framerate 30 -i spin/%04d.png \
    -filter_complex 'color=c=0xddd2d9:s=1280x832:r=30:d=6,format=rgb24[bg];
        [0:v]scale=832:832:flags=lanczos[head];
        [bg][head]overlay=0:0:format=rgb:shortest=1[portrait];
        [portrait][1:v]overlay=838:0:format=rgb:shortest=1,format=yuv420p' \
    -frames:v 180 -c:v libx264 -crf 15 -movflags +faststart Naomi-Turn.mp4
