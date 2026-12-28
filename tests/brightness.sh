#!/usr/bin/env bash
# No hardware access. A delayed response models DDC on a pair of displays.
set -euo pipefail
tmp=$(mktemp -d /tmp/sorae-brightness.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp XDG_CACHE_HOME=$tmp
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
sed 's/readonly property string topology:.*/readonly property string topology: "DP-3\\nDP-4"/' ui/services/DisplayLevels.qml > "$tmp/DisplayLevels.qml"
mkdir "$tmp/sorae"
echo '[{"id":"card2-DP-3","level":51},{"id":"card2-DP-4","level":72},{"id":"card2-DP-5","level":10}]' > "$tmp/sorae/brightness.json"
cat >"$tmp/fake" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$HOME/requests"
echo "$EPOCHREALTIME" >> "$HOME/start"
sleep .15
if [[ $# == 1 ]]; then
    echo '{"ok":true,"devices":[{"id":"card2-DP-3","level":51},{"id":"card2-DP-4","level":72}]}'
elif [[ "$3" = 9 ]]; then
    echo '{"ok":false}'
    exit 1
else
    id=$2
    [[ "$id" != DP-* ]] || id=card2-$id
    printf '{"ok":true,"id":"%s","level":%s}\n' "$id" "$3"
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
            if (Quickshell.env("COLD_WRITE") === "1") {
                if (levels.displays.length || levels.busy || levels.preview("DP-3") !== null) return;
                console.log("SLIDER_START", Date.now());
                levels.adjust("DP-3",54);
                if (levels.preview("DP-3") !== 54 || levels.displays.length) return;
                levels.adjust("DP-3",68);
                levels.adjust("DP-3",72);
                if (levels.preview("DP-3") !== 72 || levels.preview("DP-4") !== null) return;
                settle.start();
                return;
            }
            if (Quickshell.env("EMPTY_CACHE") === "1") {
                if (!levels.busy && levels.displays.length === 0) Qt.quit();
                return;
            }
            if (levels.displays.length !== 2 || levels.busy) return;
            for (let i=0;i<10;i++) levels.readCache();
            if (levels.busy) return;
            levels.probe();
            if (!levels.busy || levels.writing || levels.displays[1].level !== 72) return;
            levels.adjust("card2-DP-4",61);
            levels.adjust("card2-DP-4",60);
            if (levels.preview("DP-4") !== 60 || levels.preview("DP-3") !== 51) return;
            check.start();
        }
    }
    Timer {
        id: settle
        interval: 630
        onTriggered: {
            if (levels.busy || levels.reading("DP-3")?.level !== 72) return;
            levels.adjust("DP-3",9);
            if (levels.preview("DP-3") === 9) rollback.start();
        }
    }
    Timer {
        id: rollback
        interval: 400
        onTriggered: {
            if (!levels.errorText || levels.preview("DP-3") !== 72) return;
            console.log("BRIGHTNESS_COLD_WRITE_PASS");
            Qt.quit();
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
diff -u <(printf 'brightness\nbrightness DP-4 60\n') "$tmp/requests"
mv "$tmp/requests" "$tmp/first"
mv "$tmp/sorae/brightness.json" "$tmp/saved"
export EMPTY_CACHE=1
timeout 5 quickshell -p "$tmp"
test ! -e "$tmp/requests"
echo 'invalid' > "$tmp/sorae/brightness.json"
timeout 5 quickshell -p "$tmp"
test ! -e "$tmp/requests"
echo BRIGHTNESS_NO_PROBE_PASS
mv "$tmp/start" "$tmp/initial-start"
COLD_WRITE=1 timeout 6 quickshell -p "$tmp" 2>&1 |tee "$tmp/cold-log"
grep -q BRIGHTNESS_COLD_WRITE_PASS "$tmp/cold-log"
diff -u <(printf 'brightness DP-3 54\nbrightness DP-3 72\nbrightness DP-3 9\n') "$tmp/requests"
awk -v first="$(head -1 "$tmp/start")" '/SLIDER_START/ {printf "Slider to helper: %.2f ms\n", first*1000-$NF}' "$tmp/cold-log"
