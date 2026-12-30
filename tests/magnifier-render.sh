#!/usr/bin/env bash
# Координаты у края выхода, выборка шейдера и совместимость с экранным эффектом.
set -euo pipefail
source tests/umbriel-headless.inc <<'TOML'
[effects]
in_capture = true
TOML
cat > "$tmp/grid.glsl" <<'GLSL'
vec4 screen(vec2 uv) {
    vec2 xy = floor(uv * umbriel_size / 10.0);
    return mix(vec4(.18,.65,.7,1.), vec4(.11,.1,.2,1.), mod(xy.x+xy.y, 2.0));
}
GLSL
umbriel config set effects.preset.grid "{kind='screen',shader='$tmp/grid.glsl'}"
umbriel config set effects.screen "'grid'"
start_core
umbriel outputs --json | jq -r '.[] | [.name,.logical_size.width,.logical_size.height] | @tsv' >"$tmp/outputs"
shot() {
    local output w h png
    while read -r output w h; do
        png=$("$cli" --json capture shot-region "$output" true 0 0 "$w" "$h" "$w" "$h" | jq -er .path)
        ffmpeg -nostdin -v error -i "$png" -pix_fmt gray -f rawvideo "$tmp/$output.$1"
    done <"$tmp/outputs"
}
shot original
"$cli" --json magnifier on
# Если [keybinds] нет, не заменяем встроенные сочетания Umbriel.
if umbriel config get keybinds --json >/dev/null 2>&1; then exit 1; fi
shot circle
"$cli" --json magnifier zoom-in
shot zoom
"$cli" --json magnifier off
change '{"magnifier":{"shape":"square","crisp":true,"zoom":400,"size":320}}'
"$cli" --json magnifier on
shot square
"$cli" --json magnifier off
shot restored
cd "$tmp"
python3 - <<'PY'
from pathlib import Path
import re

# На одном выходе ячейки становятся шире, на втором все пиксели неизменны.
changed = []
for row in Path('outputs').read_text().splitlines():
    name, width, height = row.split()
    def frame(label):
        raw = Path(f'{name}.{label}').read_bytes()
        assert len(raw) == int(width)*int(height)
        return raw
    base = frame('original')
    assert frame('restored') == base
    zoomed = frame('circle') != base
    changed.append(zoomed)
    for stage, step in [('circle',20), ('zoom',30), ('square',40)]:
        pixels = frame(stage)
        if not zoomed:
            assert pixels == base
            continue
        wide = [s for s in re.findall(rb'[\x50-\xff]+', pixels) if len(s) == step]
        assert len(wide) > 200, (stage, len(wide))
        if stage == 'square':
            assert sum(len(set(s)) == 1 for s in wide) > 200
assert sorted(changed) == [False, True]
print("MAGNIFIER_RENDER_PASS")
PY
