#!/bin/bash
# Источник функций blender_cli — make.sh. Эти камеры повторяют углы кадров MP4.
inspect_head() {
    local file="$1" dest="$2" mode
    for mode in toon flat bare clean volume; do
        blender_cli "$file" -P "$here/render.py" -- "$dest" "root-$mode" 680 36 60 90 120 -90
        blender_cli "$file" -P "$here/render.py" -- "$dest" "chin-$mode" 760 60 90 102 -90 -66 -48
        blender_cli "$file" -P "$here/render.py" -- "$dest" "mouth-$mode" 660 0 60 90 -90
        blender_cli "$file" -P "$here/render.py" -- "$dest" "lash-$mode" 640 90 -90
    done
    for mode in normal ao; do
        blender_cli "$file" -P "$here/render.py" -- "$dest" "root-$mode" 680 60 90 120
    done
}
