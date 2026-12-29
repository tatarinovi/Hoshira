#!/usr/bin/env bash
# No Wayland or system session. Replace all action binaries and the idle protocol.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-idle.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
mkdir -m700 "$XDG_RUNTIME_DIR" "$tmp/bin"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
unset UMBRIEL_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/power-idle.qml "$tmp/ui/test.qml"
sed -i '/^import Quickshell.Wayland$/d' "$tmp/ui/services/IdleService.qml"
cat >"$tmp/ui/services/IdleMonitor.qml" <<'QML'
import QtQuick
QtObject {
    property bool enabled
    property real timeout
    property bool respectInhibitors
    property bool isIdle: false
}
QML
for name in systemctl niri umbriel; do
    printf '%s\n' '#!/bin/sh' 'echo "$*" >> "$HOME/${0##*/}.log"' > "$tmp/bin/$name"
    chmod +x "$tmp/bin/$name"
done
export PATH="$tmp/bin:$PATH"
timeout 9 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q POWER_IDLE_PASS "$tmp/log"
# Only run logout in this disposable profile with both compositor commands mocked.
cat >"$tmp/ui/logout.qml" <<'QML'
import QtQuick
import Quickshell
import "services"
ShellRoot {
    SystemActions {
        executable: ""
        Component.onCompleted: Qt.callLater(session, "logout")
        onBusyChanged: if (!busy) Qt.callLater(Qt.quit)
        onErrorTextChanged: if (errorText) { console.log("NO_SESSION"); Qt.quit(); }
    }
}
QML
logout_test() { timeout 5 quickshell -p "$tmp/ui/logout.qml" 2>&1 | tee -a "$tmp/log"; }
logout_test
grep -q NO_SESSION "$tmp/log"
NIRI_SOCKET="$tmp/niri.sock" logout_test
NIRI_SOCKET="$tmp/stale.sock" XDG_CURRENT_DESKTOP=Umbriel logout_test
UMBRIEL_SOCKET="$tmp/umbriel.sock" logout_test
diff -u - "$tmp/umbriel.log" <<'EXPECTED'
msg session-quit skip-confirmation
msg session-quit skip-confirmation
EXPECTED
diff -u - "$tmp/niri.log" <<'EXPECTED'
msg action power-off-monitors
msg action power-on-monitors
msg action power-off-monitors
msg action power-on-monitors
msg action quit --skip-confirmation
EXPECTED
diff -u - "$tmp/systemctl.log" <<'EXPECTED'
--no-ask-password suspend
--no-ask-password suspend
EXPECTED
! grep -Eq 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign|WARN scene' "$tmp/log"
