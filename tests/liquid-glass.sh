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
cp -r ui "$tmp/"
sed -i '/^    LoginSync {/d;s/city: core.preferences.weather_city ?? ""/city: ""/' "$tmp/ui/shell.qml"
sed -i '/^    id: shell$/a\    IpcHandler { target: "liquidTest"; function choose(): void { core.prepareLiquid(true); } }' "$tmp/ui/shell.qml"
quickshell -p "$tmp/ui" >"$tmp/ui.log" 2>&1 & ui=$!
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
cmp "$tmp/config.toml" "$config.hoshira-backup"
"$cli" --json umbriel liquid-glass | jq -e '.ok and (.changed|not)'
"$cli" --json umbriel liquid-status | jq -e '.ok'
umbriel effects --json | jq '.presets[]|select(.name=="liquid-glass")'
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
