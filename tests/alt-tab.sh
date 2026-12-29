#!/usr/bin/env bash
# Check the IPC and Quickshell prerequisites on synthetic windows only.
set -euo pipefail
dir=$(mktemp -d /tmp/hoshira-alt-tab.XXXXXXXX)
cleanup() {
    local code=$?
    if (( code )); then tail -n 12 "$dir"/*.log || true; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$dir"
}
trap cleanup EXIT
export HOME=$dir XDG_RUNTIME_DIR=$dir/run XDG_CONFIG_HOME=$dir/config XDG_CACHE_HOME=$dir/cache
export XDG_DATA_HOME=$dir/data XDG_STATE_HOME=$dir/state
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY NIRI_SOCKET NIRI_CONFIG DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
export NIRI_BACKEND=headless LIBGL_ALWAYS_SOFTWARE=1 QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
mkdir -m700 "$XDG_RUNTIME_DIR"
cat >"$dir/config.kdl" <<'KDL'
xwayland-satellite { off; }
hotkey-overlay { skip-at-startup; }
animations { off; }
KDL
until_ok() {
    for _ in {1..60}; do
        if "$@"; then return; fi
        sleep .05
    done
    echo "Timeout: $*" >&2
    return 1
}
nice -n 19 niri -c "$dir/config.kdl" >"$dir/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET="$dir/run/niri.wayland-1.$compositor.sock"
until_ok test -S "$NIRI_SOCKET"
until_ok test -S "$dir/run/wayland-1"
cat >"$dir/twins.qml" <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    FloatingWindow { visible: true; title: "Twin"; color: "#d53232" }
    FloatingWindow { visible: true; title: "Twin"; color: "#325bd5" }
}
QML
nice -n 19 quickshell -p "$dir/twins.qml" >"$dir/twins.log" 2>&1 & twins=$!
ready() {
    niri msg -j windows | jq -e --argjson pid "$twins" '
        length == 2 and all(.[]; .pid==$pid and .title=="Twin")
        and (map(.app_id)|unique|length)==1
        and (map(.id)|unique|length)==2' >/dev/null
}
until_ok ready
mapfile -t ids < <(niri msg -j windows | jq -r 'sort_by(.id)[].id')
niri msg -j create-virtual-output --name SECOND --width 1200 --height 720 >/dev/null
niri msg action move-window-to-monitor --id "${ids[0]}" SECOND
focused() {
    niri msg -j windows | jq -e --argjson id "$1" '
        sort_by(.focus_timestamp.secs, .focus_timestamp.nanos) | last | .is_focused and .id==$id and .focus_timestamp!=null' >/dev/null &&
        niri msg -j focused-output | jq -e --arg output "$2" '.name==$output' >/dev/null
}
for i in 0 1 0; do
    niri msg action focus-window --id "${ids[$i]}"
    output=HEADLESS-1
    if [[ $i == 0 ]]; then output=SECOND; fi
    until_ok focused "${ids[$i]}" "$output"
done
echo ALT_TAB_TWINS_MRU_PASS
cat >"$dir/probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Wayland
ShellRoot {
    PanelWindow {
        implicitWidth: 240
        implicitHeight: 160
        ScreencopyView {
            id: preview
            anchors.fill: parent
            live: true
            captureSource: ToplevelManager.toplevels.values.find(w => w.title === "Twin") ?? null
        }
    }
    Timer {
        interval: 1200
        running: true
        onTriggered: {
            console.log("ALT_TAB_QS", ToplevelManager.toplevels.values.length, preview.captureSource?.title, preview.hasContent)
            Qt.quit()
        }
    }
}
QML
timeout 6 nice -n 19 quickshell -p "$dir/probe.qml" >"$dir/probe.log" 2>&1
grep -E 'ALT_TAB_QS 2 Twin (true|false)' "$dir/probe.log"
