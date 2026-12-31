#!/usr/bin/env bash
# Exercise real controls without connecting to the session or starting a recording.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-keyboard.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/stub DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/stub
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET XDG_SESSION_DESKTOP XDG_CURRENT_DESKTOP SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
mkdir -m700 "$tmp/run"
cp -r ui "$tmp/"
cp tests/keyboard-controls.qml "$tmp/ui/test.qml"
cat >"$tmp/ui/services/TrayMenuSource.qml" <<'QML'
import QtQuick
QtObject {
    property var menu
    readonly property var entries: menu?.children ?? []
    function trigger(entry) { menu.pick(entry.text); }
}
QML
timeout 15 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/log"
grep -q KEYBOARD_CONTROLS_PASS "$tmp/log"
! grep -E 'ERROR|WARN scene|TypeError|Binding loop|Unable to assign|ReferenceError' "$tmp/log"
