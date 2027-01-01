#!/usr/bin/env bash
# Offline launcher and settings with a private keybinds.kdl. Only the preset CLI runs.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-keys.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_STATE_HOME=$tmp/state
export XDG_DATA_HOME=$tmp/data XDG_CACHE_HOME=$tmp/cache PIPEWIRE_RUNTIME_DIR=$tmp/run
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/stub DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/stub
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
unset UMBRIEL_SOCKET XDG_SESSION_DESKTOP
export XDG_CURRENT_DESKTOP=niri
mkdir -m700 "$tmp/run" -p "$XDG_CONFIG_HOME/niri/cfg"
cp -r ui "$tmp/"
cp tests/launcher-shortcuts.qml "$tmp/ui/test.qml"
cp integrations/niri/desktop-keys.kdl "$XDG_CONFIG_HOME/niri/cfg/keybinds.kdl"
printf 'include "cfg/keybinds.kdl"\n' >"$XDG_CONFIG_HOME/niri/config.kdl"
export HOSHIRA_PRESET="$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")"
cat >"$tmp/test-cli" <<'SH'
#!/bin/sh
if [ "$1 $2" = "displays list" ]; then
    echo '{"ok":true,"outputs":{"Test":{"model":"Virtual","modes":[{"width":2560,"height":1440,"refresh_rate":60000}],"vrr_supported":false}},"plan":{"Test":{"mode":{"width":2560,"height":1440,"refresh_rate":60000},"scale":1,"x":0,"y":0,"vrr":false,"transform":"normal"}}}'
    exit 0
fi
[ "$1" = preset ] && [ "$#" -eq 2 ] || exit 1
exec "$HOSHIRA_PRESET" "$@"
SH
chmod +x "$tmp/test-cli"
printf 'import QtQuick\nQtObject { required property var connectors; function identify() {} }\n' >"$tmp/ui/settings/DisplayNumbers.qml"
printf 'import QtQuick\nQtObject {}\n' >"$tmp/ui/services/StatusService.qml"
cat >"$tmp/ui/services/CoreLink.qml" <<'QML'
import QtQuick
import Quickshell
QtObject {
    property string executable: Quickshell.env("HOME") + "/test-cli"
    property var preferences: ({})
    property var windows: []
    property var wallpapers: ({})
    property bool biriDetected: false
    function detectBiri() {}
    signal openSettingField(int page, string label, int tab)
    property bool ready: true
    signal openNetworkSettings()
    signal openKeyboardSettings()
    signal openShortcutSettings(string key)
    signal openSettings()
}
QML
timeout 15 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/log"
grep -q SHORTCUTS_PASS "$tmp/log"
cmp integrations/niri/desktop-keys.kdl "$XDG_CONFIG_HOME/niri/cfg/keybinds.kdl"
if grep -E 'ERROR|WARN scene|TypeError|Binding loop|Unable to assign|ReferenceError' "$tmp/log"; then exit 1; fi
