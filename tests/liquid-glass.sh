#!/usr/bin/env bash
set -euo pipefail
if [[ ${1:-} != --private ]]; then
    exec env -i LANG=C.UTF-8 PATH="$PATH" CARGO_TARGET_DIR="$(realpath "${CARGO_TARGET_DIR:-target}")" bash "$0" --private
fi
export QT_QPA_PLATFORM=wayland HOSHIRA_MOTION=0 XDG_SESSION_TYPE=wayland LIBGL_ALWAYS_SOFTWARE=1
export XDG_CURRENT_DESKTOP=Umbriel
source tests/umbriel-headless.inc <<'TOML'
# test
[appearance.blur]
enabled = true
client_requests = true
[output.HEADLESS-1]
mode="1280x720@60"
[output.HEADLESS-2]
mode="1920x1080@60"
scale=1.5
TOML
mkdir -p "$XDG_CONFIG_HOME/umbriel"
config=$XDG_CONFIG_HOME/umbriel/config.toml
cp "$tmp/config.toml" "$config"
# Ensure the compositor watches the same file that the settings editor uses.
umbriel config-replace "$config"
umbriel config set appearance.blur.client_requests false
if "$cli" --json umbriel liquid-glass; then exit 1; fi
cmp "$tmp/config.toml" "$config"
umbriel config unset appearance.blur.client_requests
for backend in niri biri; do
    if XDG_CURRENT_DESKTOP=$backend "$cli" --json umbriel liquid-glass; then exit 1; fi
done
cmp "$tmp/config.toml" "$config"
mkdir "$tmp/bin"
for name in loginctl systemctl nmcli ddcutil powerprofilesctl wpctl pactl opencode bluetoothctl; do
    printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/$name"
    chmod +x "$tmp/bin/$name"
done
export PATH="$tmp/bin:$PATH"
start_core
change '{"widgets":{"HEADLESS-1":[{"kind":"clock","width":260,"height":140,"x":500,"y":500,"text":"","opacity":70,"material_background":false}],"HEADLESS-2":[{"kind":"clock","width":260,"height":140,"x":500,"y":500,"text":"","opacity":70,"material_background":false,"behind_object":true}]}}'
cp -r ui "$tmp/"
sed -i '/^    LoginSync {/d;s/city: core.preferences.weather_city ?? ""/city: ""/' "$tmp/ui/shell.qml"
sed -i '/^    id: shell$/a\    Window { visible:false; LiquidControls { id: tuning; link: core } }\n    IpcHandler { target: "liquidTest"; function busy(): bool { return core.liquidBusy; } function adjust(): void { tuning.set("blur_radius", 6); } function choose(): void { core.prepareLiquid(true); } function tools(): void { deskTools.open("tools", "HEADLESS-1"); } }' "$tmp/ui/shell.qml"
WAYLAND_DEBUG=client quickshell -p "$tmp/ui" >"$tmp/ui.log" 2>&1 & ui=$!
trap 'kill "$ui" 2>/dev/null || :; wait "$ui" || :; cleanup' EXIT
panels() {
    for _ in {1..80}; do
        if umbriel layers --json | jq -e --arg n "$1" '[.[]|select(.mapped and .namespace==$n)|.output]|unique|length==2' >/dev/null; then
            echo "Both displays: $1"
            return
        fi
        sleep .1
    done
    umbriel layers --json | jq 'map(.namespace)'
    tail -15 "$tmp/ui.log"
    exit 1
}
panels quickshell
quickshell ipc --pid "$ui" call liquidTest choose
panels hoshira-liquid-panel
# A matching namespace alone does not prove that the new wl_surface has
# received the shaped effect. Verify both outputs and the desktop menu.
quickshell ipc --pid "$ui" call liquidTest tools
masks=false
for attempt in {1..60}; do
    if python3 - "$tmp/ui.log" <<'PYTEST'
import re, sys
surfaces, effects, masked = set(), {}, set()
for line in open(sys.argv[1], errors="replace"):
    if 'get_layer_surface(' in line and '"hoshira-liquid-panel"' in line:
        surfaces.add(re.search(r'wl_surface#(\d+)', line)[1])
    if m := re.search(r'get_background_effect\(new id ext_background_effect_surface_v1#(\d+), wl_surface#(\d+)', line):
        effects[m[1]] = m[2]
    if m := re.search(r'ext_background_effect_surface_v1#(\d+)\.set_blur_region\(wl_region#', line):
        masked.add(effects.get(m[1]))
# Both monitors have 1280 × 720 logical pixels and a centred 260 × 140 clock.
with open(sys.argv[1], errors="replace") as trace:
    bands = [line for line in trace if re.search(r'wl_region#\d+\.add\(510, 3\d+, 260, \d+\)', line)]
sys.exit(not (len(surfaces) >= 5 and surfaces <= masked and len(bands) >= 2))
PYTEST
    then masks=true; break; fi
    sleep .05
done
[[ $masks == true ]] || { echo "Missing Liquid Glass clip"; exit 1; }
cmp "$tmp/config.toml" "$config.hoshira-backup"
"$cli" --json umbriel liquid-glass | jq -e '.ok and (.changed|not)'
"$cli" --json umbriel liquid-status | jq -e '.ok'
umbriel effects --json | jq '.presets[]|select(.name=="liquid-glass")'
original=$("$cli" --json umbriel liquid-status | jq -c .controls)
quickshell ipc --pid "$ui" call liquidTest adjust
for attempt in {1..40}; do
    if [[ $(quickshell ipc --pid "$ui" call liquidTest busy) == false ]]; then break; fi
    sleep .08
done
"$cli" --json umbriel liquid-status | jq -e '.controls.blur_radius==6'
tuned=$(jq -c '.blur_radius=7 | .blur_passes=4 | .refraction=-13 | .bezel=9 | .dispersion=6 | .highlight=75 | .outline=12 | .tint="#1234565a"' <<<"$original")
"$cli" --json umbriel liquid-set "$tuned" | tee "$tmp/response"
jq -e --argjson expected "$tuned" '.ok and .changed and .controls==$expected' "$tmp/response"
umbriel config dump --json | jq -e '.effective.effects.preset["liquid-glass"].glass.refraction==24'
cp "$config" "$tmp/preserved"
if "$cli" --json umbriel liquid-set "$(jq -c '.blur_radius=17' <<<"$original")"; then exit 1; fi
cmp "$config" "$tmp/preserved"
"$cli" --json umbriel liquid-set "$original" | jq -e --argjson expected "$original" '.ok and .controls==$expected'
kill "$ui"
wait "$ui" || :
quickshell -p "$tmp/ui" >>"$tmp/ui.log" 2>&1 & ui=$!
panels hoshira-liquid-panel
change '{"component_style":"expressive"}'
panels quickshell
change '{"component_style":"classic"}'
panels hoshira-liquid-panel
change '{"glass_material":"classic"}'
panels quickshell
if grep -E 'ReferenceError|TypeError|Binding loop|Unable to assign' "$tmp/ui.log"; then exit 1; fi
