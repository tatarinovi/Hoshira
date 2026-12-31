#!/usr/bin/env bash
# No compositor or system session. Replace all action binaries and idle monitors.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-umbriel-ui.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
mkdir -m700 "$tmp/run" "$tmp/bin"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
unset UMBRIEL_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software NIRI_SOCKET=$tmp/unused
for name in niri umbriel systemctl; do
    printf '%s\n' '#!/bin/sh' 'echo "${0##*/} $*" >> "$HOME/commands"' > "$tmp/bin/$name"
    chmod +x "$tmp/bin/$name"
done
export PATH="$tmp/bin:$PATH"
switcher=integrations/switcher/alt-tab
"$switcher" next
UMBRIEL_SOCKET=$tmp/socket "$switcher" next
XDG_CURRENT_DESKTOP=other:UMBRIEL "$switcher" previous
export XDG_SESSION_DESKTOP=Umbriel
"$switcher" next

tools/build-preview "$tmp/build"
check_id() {
    local status=0
    "$tmp/build/hoshira-preview" "$2" || status=$?
    [[ $status == "$1" ]]
}
# 4 means valid ID and no display. 2 means rejected before Wayland.
check_id 4 1234
check_id 4 'window-00000001:0123456789abcdef'
check_id 2 'window-00000001:0123456789abcdefg'
check_id 2 ''
check_id 2 $'bad\nid'
check_id 2 'окно'

mkdir "$tmp/services"
cp -r ui/i18n "$tmp/"
cp ui/services/{KeepAwake,NaomiPerch}.qml "$tmp/services/"
cp ui/services/KeyboardLayouts.js "$tmp/"
sed '/^import Quickshell.Wayland$/d' ui/services/IdleService.qml > "$tmp/services/IdleService.qml"
cat > "$tmp/services/IdleMonitor.qml" <<'QML'
import QtQuick
QtObject {
    property bool enabled
    property real timeout
    property bool respectInhibitors
    property bool isIdle: false
}
QML
cat > "$tmp/services/CoreLink.qml" <<'QML'
import QtQuick
QtObject {
    property bool ready: true
    property bool needsUpdate: false
    property bool umbriel: true
    property bool activityTracking: false
    property string idleIssue: ""
    property var preferences: ({idle_screen_minutes:1})
    property var desktop: null
    property var sent: []
    signal lockRequested()
    signal monitorPowerResult(var requestedOn)
    function send(message) { sent.push(message); }
}
QML
# The entry point must contain both the services and their sibling i18n directory.
{ echo 'import "services"'; cat tests/umbriel-ui.qml; } > "$tmp/test.qml"
timeout 8 quickshell -p "$tmp/test.qml" 2>&1 | tee "$tmp/log"
grep -q UMBRIEL_UI_PASS "$tmp/log"
diff -u - "$tmp/commands" <<'EXPECTED'
niri msg action focus-window-previous
umbriel msg window-focus-last
umbriel msg window-focus-last
umbriel msg window-focus-last
EXPECTED
! grep -Eq 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign|WARN scene|Socket error' "$tmp/log"
