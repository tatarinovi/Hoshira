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
mkdir -p "$work" "$out/review"/{raw,imports}
export BLENDER_USER_CONFIG="$work/config" BLENDER_USER_SCRIPTS="$work/user"
export BLENDER_USER_EXTENSIONS="$work/ext" XDG_CACHE_HOME="$work/cache"
export OMP_NUM_THREADS=3 OPENBLAS_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
blender_cli() {
    nice -n 10 "${BLENDER:-blender}" -b --factory-startup --disable-autoexec -t "${THREADS:-4}" --python-exit-code 1 "$@"
}
reopen() {
    local script="$1"
    shift
    blender_cli "$out/master.blend" -P "$here/$script.py" -- "$@"
}
checkpoint="$here/../checkpoints/06/master.blend"
previous="$here/../checkpoints/body01/master.blend"
blender_cli "$checkpoint" -P "$here/figure.py" -- "$out/master.blend"
reopen body_audit "$out/review/audit.json"
reopen joints "$out/review/joints.json"
blender_cli "$previous" -P "$here/joints.py" -- "$out/review/joints_01.json"
reopen body_delta "$out/review/delta.json"
reopen export "$out/Naomi-body.glb"
reopen export "$out/Naomi-body-ears.glb" --ears
reopen check "$out/review/imports" "$out/Naomi-body.glb" "$out/Naomi-body-ears.glb"
"${PYTHON:-python3}" -I "$here/viewer.py" --body "$out/Naomi-body-ears.glb" "$out/preview.html"
source "$here/body_capture.sh"
capture_before
capture_body
blender_cli "$checkpoint" -P "$here/render.py" -- "$work/portrait" toon 1080 0 45 -90
for angle in +000 +045 -090; do
    cp "$work/portrait/toon_$angle.png" "$out/review/raw/before_portrait_$angle.png"
done
"${PYTHON:-python3}" -I "$here/body_sheets.py" "$out/review" "${REFERENCES:-$here/../local/refs}"
"${PYTHON:-python3}" -I "$here/body_validate.py" "$out"
