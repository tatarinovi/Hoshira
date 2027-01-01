#!/usr/bin/env bash
set -euo pipefail
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
export HOME=$d XDG_RUNTIME_DIR=$d XDG_CONFIG_HOME=$d/config XDG_DATA_HOME=$d/data XDG_CACHE_HOME=$d/cache XDG_STATE_HOME=$d/state
unset WAYLAND_SOCKET WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS UMBRIEL_SOCKET NIRI_SOCKET
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -r ui "$d/"
cp tests/widget-bluetooth.qml "$d/ui/test.qml"
timeout 10 quickshell -p "$d/ui/test.qml" >"$d/log" 2>&1 || { tail -15 "$d/log"; exit 1; }
if grep -E 'WARN|ERROR' "$d/log"; then exit 1; fi
grep BLUETOOTH_WIDGET_PASS "$d/log"
if [[ -n ${1:-} ]]; then cp "$d/bluetooth.png" "$1/"; fi
