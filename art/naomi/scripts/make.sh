#!/bin/bash
# Запуск из любого каталога. Отдельный каталог на каждую пробу или поставку.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:?Укажите новый каталог для версии}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
if test -e "$out/master.blend"; then
    echo "Здесь уже есть master.blend. Выберите новый каталог." >&2
    exit 1
fi
work="$out/local"
mkdir -p "$work" "$out/review"/{close,desktop,imports,before}
export BLENDER_USER_CONFIG="$work/config" BLENDER_USER_SCRIPTS="$work/user"
export BLENDER_USER_EXTENSIONS="$work/ext" XDG_CACHE_HOME="$work/cache"
export OMP_NUM_THREADS=3 OPENBLAS_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
blender_cli() {
    nice -n 10 "${BLENDER:-blender}" -b --factory-startup --disable-autoexec -t "${THREADS:-8}" --python-exit-code 1 "$@"
}
reopen() {
    local script="$1"
    shift
    blender_cli "$out/master.blend" -P "$here/$script.py" -- "$@"
}
checkpoint="$here/../checkpoints/05/master.blend"
blender_cli "$checkpoint" -P "$here/seating.py" -- "$out/master.blend"
reopen export "$out/Naomi.glb"
reopen export "$out/Naomi-ears.glb" --ears
reopen check "$out/review/imports" "$out/Naomi.glb" "$out/Naomi-ears.glb"
"${PYTHON:-python3}" "$here/viewer.py" "$out/Naomi-ears.glb" "$out/preview.html"
for style in toon clay; do
    blender_cli "$checkpoint" -P "$here/render.py" -- "$out/review/before" "$style" 1080 0 45 90 180 -45 -90
    reopen render "$out/review/desktop" "$style" 120
    reopen render "$out/review/close" "$style" 1080 0 45 90 135 180 -90 -45 31
done
for style in smile sculpt; do
    blender_cli "$checkpoint" -P "$here/render.py" -- "$out/review/before" "$style" 900 0 45 -45 90 -90
    reopen render "$out/review/close" "$style" 900 0 45 -45 90 -90
done
reopen render "$out/review/close" bare 1080 0 90 45 -45 -90
blender_cli "$checkpoint" -P "$here/render.py" -- "$out/review/before" anatomy 768 0 45 90 180 -45 -90
reopen render "$out/review/close" anatomy 768 0 45 90 180 -45 -90
blender_cli "$checkpoint" -P "$here/render.py" -- "$out/review/before" relief 1000 0 45
reopen render "$out/review/close" relief 1000 0 45
reopen render "$out/review/close" wire 1080 31
source "$here/inspection.sh"
inspect_head "$checkpoint" "$out/review/before"
inspect_head "$out/master.blend" "$out/review/close"
reopen render "$out/review/close" ears 900 0 45 90 180
"${PYTHON:-python3}" "$here/measure.py" "$out/review/close"
"${PYTHON:-python3}" "$here/front_check.py" "$out/review"
"${PYTHON:-python3}" "$here/profile_check.py" "$out/review"
"${PYTHON:-python3}" "$here/sheets.py" "$out/review" "${REFERENCES:-$here/../local/refs}"
if [[ "${VIDEO:-1}" == 1 ]]; then
    reopen orbit "$work/orbit" 900
    bash "$here/encode.sh" "$work/orbit" "$out/Naomi-360.mp4"
    if test -f "${checkpoint%/*}/Naomi-360.mp4"; then
        "${PYTHON:-python3}" -I "$here/frames.py" "${checkpoint%/*}/Naomi-360.mp4" "$out/Naomi-360.mp4" "$out/review"
    fi
fi
