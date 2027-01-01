#!/usr/bin/env bash
# Only synthetic task names and loads. No process listing from the host.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-top.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_STATE_HOME=$tmp/state
export XDG_DATA_HOME=$tmp/data XDG_CACHE_HOME=$tmp/cache PIPEWIRE_RUNTIME_DIR=$tmp/run
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/stub DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/stub
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
mkdir -m700 "$tmp/run" "$tmp/modules" "$tmp/services"
cp -r ui/{design,assets,i18n} "$tmp/"
cp ui/modules/Performance{Page,Plot}.qml "$tmp/modules/"
cp ui/services/{TopProcesses,PerformanceClient}.qml "$tmp/services/"
cp tests/performance-top.qml "$tmp/shell.qml"
cat > "$tmp/services/CoreLink.qml" <<'QML'
import QtQuick
import Quickshell
QtObject {
    property string executable: Quickshell.env("HOME") + "/sampler"
    property bool ready: true
    property bool performanceSupported: true
    property int performanceClients: 0
    property var samples: [{time_ms:1000,cpu:50,gpu:30,ram:{used:1024,total:4096}}]
    function send(message) {}
}
QML
cat > "$tmp/sampler" <<'SH'
#!/bin/sh
[ "$1 $2" = "performance top" ] || exit 1
echo "$3" >> "$HOME/calls"
case "$3" in
    cpu)
        sleep .25
        echo '{"ok":true,"unit":"%","processes":[{"name":"<CPU>","value":37.1,"count":2}]}'
        ;;
    ram) echo '{"ok":true,"unit":"MiB","processes":[{"name":"Memory","value":12.5,"count":1}]}' ;;
    *) exit 1 ;;
esac
SH
chmod +x "$tmp/sampler"
timeout 18 quickshell -p "$tmp" 2>&1 |tee "$tmp/log"
grep -q TOP_PROCESSES_PASS "$tmp/log"
[[ $(cat "$tmp/calls") == $'cpu\ncpu\nram\ncpu\nram' ]]
if grep -E 'ERROR|WARN scene|TypeError|Binding loop|Unable to assign|ReferenceError' "$tmp/log"; then exit 1; fi
