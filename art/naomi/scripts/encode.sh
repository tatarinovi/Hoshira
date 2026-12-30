#!/bin/bash
# PNG уже содержат движение камеры. Без интерполяции и дублирования первого кадра.
set -eu
frames="${1:?Каталог кадров}"
out="${2:?Файл MP4}"
for ((i=0;i<180;i++)); do
    printf -v file '%s/%04d.png' "$frames" "$i"
    test -s "$file" || { echo "Отсутствует $file" >&2; exit 1; }
done
ffmpeg -v error -nostdin -n -framerate 30 -start_number 0 -i "$frames/%04d.png" \
    -frames:v 180 -an -vf 'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p' \
    -color_primaries bt709 -colorspace bt709 -color_trc bt709 \
    -c:v libx264 -preset slow -threads 6 -crf 14 -movflags +faststart "$out"
