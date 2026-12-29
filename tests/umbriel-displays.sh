#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-display-test.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET SESSION_MANAGER
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
mkdir -m700 "$tmp/run" "$tmp/bin"
export PATH="$tmp/bin:$PATH"
cp -a ui "$tmp/"
cp tests/umbriel-displays.qml "$tmp/ui/test.qml"
# There is no Wayland layer-shell backend on the offscreen platform.
cat >"$tmp/ui/settings/DisplayNumbers.qml" <<'QML'
import QtQuick
QtObject { required property var connectors; function identify() {} }
QML
cat >"$tmp/bin/umbriel" <<'MOCK'
#!/bin/sh
test "$*" = "subscribe outputs" || exit 1
cat <<'JSON'
{"event":"outputs","data":[{"name":"DP-1","enabled":true,"model":"Wide","config_name":"Display 1","position":{"x":0,"y":0},"scale":1,"transform":"normal","adaptive_sync":false,"modes":[{"width":2560,"height":1440,"refresh_mhz":164836,"current":true},{"width":2560,"height":1440,"refresh_mhz":59951,"preferred":true},{"width":1920,"height":1080,"refresh_mhz":60000}]},{"name":"HDMI-A-1","enabled":true,"model":"Slim","position":{"x":2560,"y":0},"scale":1,"transform":"normal","adaptive_sync":null,"modes":[{"width":2560,"height":1440,"refresh_mhz":164999,"current":true}]}]}
JSON
exec sleep 9
MOCK
chmod +x "$tmp/bin/umbriel"
timeout 8 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q UMBRIEL_DISPLAYS_PASS "$tmp/log"
! grep -Eq 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign|WARN scene|Socket error' "$tmp/log"
