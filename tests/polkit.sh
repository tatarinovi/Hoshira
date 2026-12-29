#!/usr/bin/env bash
# No real system bus, authentication request or password.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    dir=$(mktemp -d /tmp/hoshira-polkit.XXXXXXXX)
    trap 'rm -rf -- "$dir"' EXIT
    export HOME=$dir XDG_CONFIG_HOME=$dir/config XDG_CACHE_HOME=$dir/cache
    export XDG_STATE_HOME=$dir/state XDG_DATA_HOME=$dir/data XDG_RUNTIME_DIR=$dir/run
    mkdir -m700 "$dir/run"
    unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
    export QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=hoshira
    cat > "$dir/bus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 3 30 dbus-run-session --config-file="$dir/bus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-polkit.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
cleanup() {
    if (( $? )); then tail -n 20 "$HOME"/*.log; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
}
trap cleanup EXIT
echo 'hotkey-overlay { skip-at-startup; }' >"$HOME/config.kdl"
NIRI_BACKEND=headless niri -c "$HOME/config.kdl" > "$HOME/niri.log" 2>&1 & compositor=$!
python3 tests/polkit.py >"$HOME/mock.log" 2>&1 &
export WAYLAND_DISPLAY=wayland-1 HOSHIRA_DEV_RELOAD=1 HOSHIRA_POLKIT=1
until_ok() {
    for _ in {1..70}; do if "$@"; then return; fi; sleep .06; done
    echo "Timeout: $*" >&2
    return 1
}
until_ok test -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock"
until_ok test -S "$XDG_RUNTIME_DIR/wayland-1"
until_ok grep -q ready "$HOME/mock.log"
cp -r ui "$HOME/"
# Allow only the private bus, in this test copy.
sed -i 's/readonly property string systemBus:.*/readonly property string systemBus: ""/' "$HOME/ui/services/PolkitService.qml"
cat >"$HOME/ui/shell.qml" <<'QML'
import QtQuick
import Quickshell
import "services"
ShellRoot {
    DevReload {}
    PolkitService { displayName: ""; locked: false }
}
QML
quickshell -p "$HOME/ui" >"$HOME/agent.log" 2>&1 & shell=$!
ready() { [[ $(quickshell ipc --pid "$shell" call polkit registered 2>/dev/null) == "$1" ]]; }
until_ok ready true
quickshell ipc --pid "$shell" call hoshiraDev reload
loaded_twice() { [[ $(grep -c 'Configuration Loaded' "$HOME/agent.log") -ge 2 ]]; }
until_ok loaded_twice
until_ok ready true
[[ $(grep -c '^register$' "$HOME/mock.log") == 1 ]]
if grep -E 'WARN scene|ERROR|TypeError|ReferenceError' "$HOME/agent.log"; then exit 1; fi
kill "$shell"
wait "$shell" || true
touch "$HOME/busy"
quickshell -p "$HOME/ui" >"$HOME/busy.log" 2>&1 & shell=$!
until_ok grep -q 'failed to register listener' "$HOME/busy.log"
until_ok ready false
kill "$shell"
wait "$shell" || true
echo POLKIT_REGISTRATION_PASS
# The UI test loads only the dialog with a local synthetic flow.
cp tests/polkit.qml "$HOME/ui/test.qml"
timeout 9 quickshell -p "$HOME/ui/test.qml" >"$HOME/form.log" 2>&1
grep POLKIT_DIALOG_PASS "$HOME/form.log"
if grep -E 'WARN scene|ERROR|TypeError|ReferenceError|erase-on-|dummy' "$HOME/form.log"; then exit 1; fi
# Check the real layer surface while replacing only the listener in the private copy.
cat >"$HOME/ui/services/PolkitBackend.qml" <<'QML'
import QtQuick
QtObject {
    property bool isRegistered: true
    property var flow: null
}
QML
# Inspect the test copy only. No production IPC for the prompt.
sed -i '/^    Variants {/i\    readonly property var layers: overlays.instances
/^    Variants {/a\        id: overlays' "$HOME/ui/services/PolkitService.qml"
cat >"$HOME/ui/layer.qml" <<'QML'
import QtQuick
import Quickshell
import QtTest
import "services"
ShellRoot {
    PolkitService { id: service; displayName: Quickshell.screens[Quickshell.screens.length - 1].name; locked: false }
    QtObject {
        id: request
        property bool isCancelled: false
        property bool isCompleted: false
        property bool isResponseRequired: true
        property string message: "Изменить параметры сети"
        property string actionId: "org.example.test"
        property var selectedIdentity: ({string:"demo"})
        function cancelAuthenticationRequest() { isCancelled = true }
    }
    TestCase {
        id: check
        when: false
        function runLayer() {
            tryCompare(service, "registered", true);
            service.listener.flow = request;
            tryCompare(service, "pending", true);
            tryVerify(() => service.layers.length === Quickshell.screens.length);
            let prompts = 0;
            for (const layer of service.layers) {
                tryCompare(layer, "width", layer.screen.width);
                tryCompare(layer, "height", layer.screen.height);
                const field = findChild(layer.contentItem, "polkitResponse");
                compare(!!field, layer.screen.name === service.displayName);
                if (field) {
                    prompts++;
                    const form = layer.contentItem.children[0];
                    verify(form.height > 100 && form.width === 470);
                    verify(Math.abs(form.x * 2 + form.width - layer.width) <= 1);
                    verify(Math.abs(form.y * 2 + form.height - layer.height) <= 1);
                    tryVerify(() => field.activeFocus);
                }
            }
            compare(prompts, 1);
            console.log("SHOW_LAYER");
            wait(700);
            service.locked = true;
            tryCompare(request, "isCancelled", true);
            tryCompare(service, "pending", false);
            tryVerify(() => service.layers.length === 0);
            console.log("POLKIT_LOCK_PASS");
        }
    }
    Timer {
        interval: 100; running: true
        onTriggered: {
            try { check.runLayer() } catch(e) { console.error(e.stack) }
            Qt.quit();
        }
    }
}
QML
export NIRI_SOCKET="$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock"
expected=1
if niri msg create-virtual-output --help >/dev/null 2>&1; then
    niri msg create-virtual-output --width 1280 --height 720
    expected=2
fi
quickshell -p "$HOME/ui/layer.qml" >"$HOME/layer.log" 2>&1 & shell=$!
until_ok grep -q SHOW_LAYER "$HOME/layer.log"
check_layer(){ [[ $(niri msg layers | grep -c hoshira-polkit) -eq $expected ]]; }
until_ok check_layer
wait "$shell"
grep POLKIT_LOCK_PASS "$HOME/layer.log"
if grep -E 'WARN scene|ERROR|TypeError|ReferenceError' "$HOME/layer.log"; then exit 1; fi
