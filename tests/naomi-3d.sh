#!/usr/bin/env bash
# Запускать после tools/build-naomi-3d. Проверка в двух вложенных композиторах.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    test -x "${HOSHIRA_TEST_NAOMI_BUILD:-ui/assets/naomi}/hoshira-naomi-3d"
    root=$(mktemp -d /tmp/hoshira-naomi-test.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config
    export XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_SOCKET WAYLAND_DISPLAY NIRI_SOCKET UMBRIEL_SOCKET SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME XDG_SESSION_DESKTOP QT_QUICK_BACKEND
    export XDG_CURRENT_DESKTOP=hoshira
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 3 60 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-naomi-test.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
echo 'hotkey-overlay { skip-at-startup; }' > "$HOME/config.kdl"
kwin_wayland --virtual --width 1366 --height 768 --socket virtual >"$HOME/kwin.log" 2>&1 & kwin=$!
trap 'kill "${core:-}" 2>/dev/null || true; tail -24 "$HOME/shell.log" 2>/dev/null || true; kill "${shell:-}" "${compositor:-}" "$kwin" 2>/dev/null || true' EXIT
wait_for() {
    for _ in {1..145}; do if "$@"; then return; fi; sleep .12; done
    return 1
}
wait_for test -S "$XDG_RUNTIME_DIR/virtual"
WAYLAND_DISPLAY=virtual niri -c "$HOME/config.kdl" >"$HOME/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1
export NIRI_SOCKET="$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock"
wait_for test -S "$NIRI_SOCKET"
cp -r ui "$HOME/"
if [[ -n ${HOSHIRA_TEST_NAOMI_BUILD:-} ]]; then
    cp "$HOSHIRA_TEST_NAOMI_BUILD"/{desktop.qml,desktop.html,hoshira-naomi-3d} "$HOME/ui/assets/naomi/"
fi
cat > "$HOME/ui/probe.qml" <<'QML'
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "layout"
import "services"
ShellRoot {
    CoreLink { id: core }
    NaomiOverlay {
        id: overlay
        link: core
        chat: core.naomiChat
        preferences: core.preferences
    }
    TestCase {
        id: input
        when: false
        function grab(hold) {
            const item = findChild(overlay.contentItem, "naomi-carry");
            const mid = Math.round(item.width / 2), y = Math.round(item.height * .35);
            if (hold) {
                mousePress(item, mid, y, Qt.LeftButton);
                wait(100);
                if (item.dragging) return "click";
                mouseMove(item, mid-160, y-180, 20, Qt.LeftButton);
                wait(560);
                if (!item.dragging || overlay.petting) return "miss";
                if (Math.abs(item.figureX + mid - item.target.x) > 1 ||
                    Math.abs(item.figureY + .092*item.height - item.target.y) > 1) return "offset";
                const origin = item.grabOrigin;
                for (let i = 0; i < 40; ++i) {
                    mouseMove(item, mid - 160 - 6*i, y - 180 + i, 2, Qt.LeftButton);
                    if (item.windowX !== origin.x || item.windowY !== origin.y) return "moving-input";
                    if (Math.abs(item.figureX + mid - (origin.x + mid - 160 - 6*i)) > 1)
                        return "stale";
                }
                return "held";
            }
            mouseRelease(item, mid, item.height * .092, Qt.LeftButton);
            wait(1050);
            return item.busy ? "stuck" : "free";
        }
        function tap() {
            const item = findChild(overlay.contentItem, "naomi-carry");
            const x = item.width/2, y = item.height*.46;
            mousePress(item,x,y);
            wait(90);
            if (overlay.touching) return false;
            mouseRelease(item,x,y);
            wait(160);
            return overlay.touch > .8 && !overlay.petting && !core.naomiChat.view;
        }
        function stroke(level) {
            const item = findChild(overlay.contentItem, "naomi-carry");
            const mid = Math.round(item.width / 2), y = Math.round(item.height * level / 100);
            mouseMove(item, mid, y);
            wait(200);
            if (overlay.petting) return "hover";
            for (let i=0; i<6; i++) {
                mouseMove(item, mid - 15 + i*6, y);
                wait(12);
            }
            wait(240);
            if (overlay.petting) return "pass";
            for (let i=0; i<110; i++) {
                mouseMove(item, mid + Math.round(18*Math.sin(i*.39)), y);
                wait(18);
            }
            mouseMove(item, mid, item.height * .6);
            wait(200);
            return overlay.petting ? "pet" : "miss";
        }
    }
    IpcHandler {
        function tap():bool { return input.tap(); }
        function stroke(level:int):string { return input.stroke(level); }
        function grab(hold:bool):string { return input.grab(hold); }
        target:"naomiTest"
        function mode():string {return !overlay.entered ? "waiting" : overlay.threeD ? "3D" : "flat";}
    }
}
QML
bin="${CARGO_TARGET_DIR:-target}/debug/hoshira"
"$bin" core >"$HOME/core.log" 2>&1 & core=$!
configure(){ "$bin" --json config set preferences "$1" >/dev/null; }
wait_for configure '{"naomi_enabled":true,"naomi_scale":150,"naomi_output":"winit"}'
quickshell -p "$HOME/ui/probe.qml" >"$HOME/shell.log" 2>&1 & shell=$!
call(){ quickshell ipc --pid "$shell" call naomiTest "$@"; }
mode(){ [[ $(call mode 2>/dev/null) == "$1" ]]; }
shot(){
    sleep .7
    niri msg layers | grep -q 'hoshira-naomi-3d'
    if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then
        niri msg action screenshot-screen --show-pointer false --path "$HOSHIRA_TEST_SHOTS/$1.png"
    fi
}
wait_for mode flat
configure '{"naomi_3d":{"enabled":true,"outfit":"eclipse"}}'
wait_for mode 3D
shot eclipse
[[ $(call tap) == true ]]
shot touch
[[ $(call stroke 55) == miss ]]
[[ $(call stroke 35) == pet ]]
sleep 3
result=$(call stroke 19)
echo "stroke $result"
[[ $result == pet ]]
shot pet
result=$(call grab true)
echo "grip $result"
[[ $result == held ]]
shot held
[[ $(call grab false) == free ]]
configure '{"naomi_3d":{"outfit":"afterglow"}}'
shot afterglow
configure '{"naomi_3d":{"enabled":false}}'
wait_for mode flat
mv "$HOME/ui/assets/naomi/hoshira-naomi-3d" "$HOME/absent"
configure '{"naomi_3d":{"enabled":true,"outfit":"nova"}}'
sleep .5
mode waiting
if niri msg layers | grep -q 'hoshira-naomi-3d'; then exit 1; fi
echo NAOMI_3D_PASS
