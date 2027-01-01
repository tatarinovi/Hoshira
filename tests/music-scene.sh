#!/usr/bin/env bash
set -euo pipefail
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
export HOME=$d XDG_RUNTIME_DIR=$d XDG_CONFIG_HOME=$d/config XDG_DATA_HOME=$d/data XDG_CACHE_HOME=$d/cache XDG_STATE_HOME=$d/state
unset PIPEWIRE_RUNTIME_DIR PIPEWIRE_REMOTE PIPEWIRE_CORE WAYLAND_SOCKET WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS UMBRIEL_SOCKET NIRI_SOCKET
cp -r ui "$d/"
cp tests/music-scene.qml "$d/ui/"
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 10 quickshell -p "$d/ui/music-scene.qml" >"$d/log" 2>&1 || { tail -15 "$d/log"; exit 1; }
grep MUSIC_SCENE_PASS "$d/log"
if grep -E 'WARN scene|ERROR scene|ERROR qml|TypeError|Binding loop|ReferenceError' "$d/log"; then exit 1; fi
if [[ -n ${1:-} ]]; then cp "$d/scenes.png" "$1"; fi
