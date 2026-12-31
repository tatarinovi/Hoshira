#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tools/build-motion
rustc --test --edition 2024 integrations/motion/main.rs -o target/motion/tests
target/motion/tests
python3 tests/motion-lifetime.py target/motion/hoshira-motion
dir=$(mktemp -d /tmp/hoshira-motion.XXXXXXXX)
trap 'rm -rf -- "$dir"' EXIT
export HOME=$dir XDG_CONFIG_HOME=$dir/config XDG_CACHE_HOME=$dir/cache
export XDG_STATE_HOME=$dir/state XDG_DATA_HOME=$dir/data XDG_RUNTIME_DIR=$dir/run
mkdir -m700 "$dir/run"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 HOSHIRA_MOTION=0
echo "hotkey-overlay { skip-at-startup; }" >"$dir/config.kdl"
NIRI_BACKEND=headless niri -c "$dir/config.kdl" >"$dir/niri.log" 2>&1 & compositor=$!
trap 'kill "$compositor" 2>/dev/null || true; wait "$compositor" || true; rm -rf -- "$dir"' EXIT
export WAYLAND_DISPLAY=wayland-1
for _ in {1..60}; do [[ -S "$dir/run/wayland-1" ]] && break; sleep .05; done
mkdir "$dir/layout" "$dir/services"
cp ui/layout/CursorTrail.qml "$dir/layout"
cp ui/services/CursorMotion.qml "$dir/services"
cat > "$dir/test.qml" <<'QML'
import QtQuick
import Quickshell
import "services"
import "layout"
ShellRoot {
    CursorMotion { id: cursor; enabled: true }
    CursorTrail { id: trail; modelData: Quickshell.screens[0]; motion: cursor }
    Timer {
        running: true
        interval: 40
        onTriggered: {
            cursor.receive("output 12 " + trail.modelData.name);
            cursor.receive("image 12 1 2 iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=");
            cursor.receive("move 12 100 200 98 198");
            if (trail.visible && trail.points[2] === 98 && trail.hotY === 2) console.log("MOTION_VISIBLE");
        }
    }
    Timer {
        running: true
        interval: 300
        onTriggered: {
            if (!trail.visible) console.log("MOTION_HIDDEN");
            Qt.quit();
        }
    }
}
QML
timeout 5 quickshell -p "$dir/test.qml" >"$dir/log" 2>&1 || { tail "$dir/log"; exit 1; }
cat "$dir/log"
grep -q MOTION_VISIBLE "$dir/log"
grep -q MOTION_HIDDEN "$dir/log"
! grep -Eq 'ERROR|TypeError|ReferenceError|WARN scene' "$dir/log"
