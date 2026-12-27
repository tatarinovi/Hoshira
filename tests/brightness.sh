#!/usr/bin/env bash
# No hardware access. A delayed response models DDC on a pair of displays.
set -euo pipefail
tmp=$(mktemp -d /tmp/sorae-brightness.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp XDG_CACHE_HOME=$tmp
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
cp ui/services/DisplayLevels.qml "$tmp/"
cat >"$tmp/fake" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$HOME/requests"
sleep .15
if [[ $# == 1 ]]; then
    echo '{"ok":true,"devices":[{"id":"card2-DP-3","level":51},{"id":"card2-DP-4","level":72}]}'
else
    printf '{"ok":true,"id":"%s","level":%s}\n' "$2" "$3"
fi
STUB
chmod +x "$tmp/fake"
cat >"$tmp/shell.qml" <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    DisplayLevels { id: levels; executable: Quickshell.env("HOME")+"/fake" }
    Timer {
        interval: 800
        running: true
        onTriggered: {
            if (levels.displays.length !== 2 || levels.busy) return;
            for (let i=0;i<10;i++) levels.refresh();
            if (levels.busy) return;
            levels.refresh(true);
            if (!levels.busy || levels.writing || levels.displays[1].level !== 72) return;
            levels.adjust("card2-DP-4",61);
            levels.adjust("card2-DP-4",60);
            check.start();
        }
    }
    Timer {
        id: check
        interval: 800
        onTriggered: {
            if (levels.busy || levels.errorText || levels.displays[1]?.level !== 60) return;
            console.log("BRIGHTNESS_CACHE_PASS");
            Qt.quit();
        }
    }
}
QML
timeout 5 quickshell -p "$tmp" 2>&1 |tee "$tmp/log"
grep -q BRIGHTNESS_CACHE_PASS "$tmp/log"
diff -u <(printf 'brightness\nbrightness\nbrightness card2-DP-4 60\n') "$tmp/requests"
