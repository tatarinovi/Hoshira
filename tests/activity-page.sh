#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/activity-page.qml "$tmp/ui/test.qml"
cat >"$tmp/ui/services/CoreLink.qml" <<'QML'
import QtQuick
import Quickshell
QtObject {
    readonly property string executable: Quickshell.env("HOME") + "/hoshira"
    property bool activityTracking: false
    function setOption(key: string, value: bool): void {
        if (key === "activity_tracking") activityTracking = value;
    }
}
QML
cat >"$tmp/hoshira" <<'SH'
#!/usr/bin/env bash
echo "$*" >>"$HOME/calls"
case "$*" in
    "--json activity get")
        printf '{"ok":true,"days":[{"date":"%s","apps":{"kitty":3600,"browser":10}},{"date":"%s","apps":{"browser":3600}},{"date":"%s","apps":{"kitty":31}},{"date":"%s","apps":{"old":111}}]}\n' \
              "$(date +%F)" "$(date -d '6 days ago' +%F)" "$(date -d '29 days ago' +%F)" "$(date -d '30 days ago' +%F)" ;;
    "--json activity clear") echo '{"ok":true}' ;;
    *) exit 1 ;;
esac
SH
chmod +x "$tmp/hoshira"
timeout 10 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q ACTIVITY_PAGE_PASS "$tmp/log"
[[ $(wc -l <"$HOME/calls") == 2 ]]
! grep -Eq 'ERROR|WARN|TypeError|ReferenceError|Binding loop|Unable to assign' "$tmp/log"
