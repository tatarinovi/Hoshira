#!/usr/bin/env bash
# Isolated Niri with a single client. No user sockets, titles or configuration.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-perch.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 25 "$tmp"/*.log || true; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER
export DBUS_SESSION_BUS_ADDRESS="unix:path=$tmp/none" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/none"
export LIBGL_ALWAYS_SOFTWARE=1
mkdir -m700 "$tmp/run"
cp -a ui "$tmp/"
sed -i "/^import QtQuick/a import QtTest" "$tmp/ui/naomi.qml"
sed -i "/^ShellRoot {/r tests/naomi-gestures.inc" "$tmp/ui/naomi.qml"
cp ui/services/NaomiPerch.qml "$tmp"
cat >"$tmp/config.kdl" <<'KDL'
hotkey-overlay { skip-at-startup; }
animations { off; }
layout { border { on; width 3; }; }
window-rule { open-floating true; }
KDL
cat >"$tmp/probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
ShellRoot {
    Window { flags: Qt.FramelessWindowHint; width: 650; height: 360; visible: true }
    NaomiPerch { id: perch; enabled: true }
    IpcHandler {
        target: "perch"
        function state(): string {
            const r = perch.windowRect;
            return JSON.stringify([!!perch.outputName, r.x, r.y, r.width, r.height, perch.fullscreen, perch.overview]);
        }
        function toggle(): void { perch.enabled = !perch.enabled; }
    }
}
QML
NIRI_BACKEND=headless niri -c "$tmp/config.kdl" >"$tmp/niri.log" 2>&1 & pid=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$pid.sock
for i in {1..100}; do [[ -S "$NIRI_SOCKET" ]] && break; sleep .05; done
[[ -S "$NIRI_SOCKET" ]]
quickshell -p "$tmp/probe.qml" >"$tmp/qs.log" 2>&1 & shell=$!
call() { quickshell ipc --pid "$shell" call perch "$@"; }
expect() {
    for i in {1..50}; do
        if [[ $(call state 2>/dev/null || true) == "$1" ]]; then return; fi
        sleep .06
    done
    echo "Expected $1, got $(call state)" >&2
    exit 1
}
for i in {1..100}; do
    if niri msg -j windows | jq -e '.[0].layout.window_size == [650,360]' >/dev/null; then break; fi
    sleep .05
done
read -r x y < <(niri msg -j windows | jq -r '.[0].layout.tile_pos_in_workspace_view | map(floor) | @tsv')
expect "[true,$((x+3)),$((y+3)),650,360,false,false]"
quickshell -p "$tmp/ui/naomi.qml" >"$tmp/naomi.log" 2>&1 & actor=$!
naomi() { quickshell ipc --pid "$actor" call naomi "$@"; }
check_pose() {
    for i in {1..45}; do
        if naomi status 2>/dev/null | jq -e "$1" >/dev/null 2>&1; then return; fi
        sleep .07
    done
    naomi status
    exit 1
}
check_pose '.visible and .ready and (.seated|not)'
for i in {1..120}; do
    grep -q NAOMI_GESTURES_PASS "$tmp/naomi.log" && break
    sleep .1
done
grep NAOMI_GESTURES_PASS "$tmp/naomi.log"
naomi toggle
check_pose '.visible and .seated and .ready and .onSill'
seat=$(naomi status | jq .y)
niri msg action move-floating-window -x +20 -y +20
expect "[true,$((x+23)),$((y+23)),650,360,false,false]"
check_pose ".onSill and .y == $((seat+20))"
call toggle
expect '[false,0,0,0,0,false,false]'
call toggle
expect "[true,$((x+23)),$((y+23)),650,360,false,false]"
niri msg action fullscreen-window
expect '[true,0,0,0,0,true,false]'
check_pose '.visible|not'
niri msg action fullscreen-window
expect "[true,$((x+23)),$((y+23)),650,360,false,false]"
check_pose '.visible'
niri msg action toggle-overview
expect '[true,0,0,0,0,false,true]'
check_pose '.visible|not'
naomi close
wait "$actor"
if grep -E 'WARN|ERROR|TypeError|ReferenceError|Unable to assign|Binding loop' "$tmp/qs.log" "$tmp/naomi.log"; then exit 1; fi
echo NAOMI_PERCH_PASS
