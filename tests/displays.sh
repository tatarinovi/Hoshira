#!/usr/bin/env bash
# Nested Niri in KWin, never address the caller's sockets or configuration.
set -euo pipefail
if [[ ${1-} != --session ]]; then
    root=$(mktemp -d /tmp/hoshira-displays.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config
    export XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION PIPEWIRE_RUNTIME_DIR
    export XDG_CURRENT_DESKTOP=hoshira LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 5 95 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-displays.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
export NIRI_CONFIG=$HOME/config.kdl
export HOSHIRA_TEST_BIN=$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")
mkdir -p "$HOME/cfg" "$HOME/bin" "$HOME/settings"
printf '#!/bin/sh\nexit 1\n' >"$HOME/bin/systemctl"
chmod +x "$HOME/bin/systemctl"
export PATH="$HOME/bin:$PATH"
echo 'layout { gaps 10; }' >"$HOME/cfg/layout.kdl"
printf 'include "cfg/layout.kdl"\nhotkey-overlay { skip-at-startup; }\n' >"$NIRI_CONFIG"
kwin_wayland --virtual --output-count 2 --socket virtual >"$HOME/kwin.log" 2>&1 & kwin=$!
trap 'kill "${shell:-}" "${compositor:-}" "$kwin" 2>/dev/null || true' EXIT
export WAYLAND_DISPLAY=virtual
until_ok() {
    for _ in {1..100}; do if "$@"; then return; fi; sleep .1; done
    cat "$HOME/"*.log >&2
    exit 1
}
until_ok test -S "$XDG_RUNTIME_DIR/virtual"
niri -c "$NIRI_CONFIG" > "$HOME/niri.log" 2>&1 & compositor=$!
until_ok test -S "$XDG_RUNTIME_DIR/wayland-1"
export NIRI_SOCKET=$(echo "$XDG_RUNTIME_DIR"/niri.wayland-1.*.sock)
[[ -S "$NIRI_SOCKET" ]]
export WAYLAND_DISPLAY=wayland-1
start=$("$HOSHIRA_TEST_BIN" displays list)
new=$(jq -c '{before:.plan,next:(.plan | map_values(.scale=1.25))}' <<<"$start")
"$HOSHIRA_TEST_BIN" displays profiles save "Рабочий стол" "$(jq -c .plan <<<"$start")" |jq -e '.profiles["Рабочий стол"].plan.winit.scale==1'
"$HOSHIRA_TEST_BIN" displays profiles |jq -e '.profiles|length==1'
if "$HOSHIRA_TEST_BIN" displays profiles save "Рабочий стол" "$(jq -c .next <<<"$new")"; then exit 1; fi
"$HOSHIRA_TEST_BIN" displays profiles delete "Рабочий стол" |jq -e '.profiles=={}'
if [[ ${HOSHIRA_TEST_DISPLAY_TIMEOUT:-0} == 1 ]]; then
    starttime=$SECONDS
    "$HOSHIRA_TEST_BIN" displays preview "$new" < <(sleep 30) |jq -se '.[0].event=="preview" and .[1].saved==false'
    (( SECONDS - starttime >= 20 && SECONDS - starttime < 30 ))
    [[ $("$HOSHIRA_TEST_BIN" displays list) == "$start" ]]
fi
"$HOSHIRA_TEST_BIN" displays preview "$new" </dev/null |jq -se '.[0].event=="preview" and .[1].saved==false'
[[ $("$HOSHIRA_TEST_BIN" displays list) == "$start" ]]
[[ $(wc -l <"$HOME/cfg/layout.kdl") == 1 ]]
cp -r ui/design ui/i18n ui/assets ui/services ui/auth "$HOME/"
mkdir -p "$HOME/modules"
cp ui/modules/PolkitDialog.qml "$HOME/modules/"
cp ui/settings/{Displays,DisplayNumbers,DisplayProfiles,SettingsGroup,PageText,ResetButton,SettingToggle}.qml "$HOME/settings/"
sed -i '/id: page$/a function choose(keep: bool): void { if (keep) saveButton.click(); else cancelButton.click(); }
/onClicked: page\.respond(false)/i id: cancelButton
/onClicked: page\.respond(true)/i id: saveButton' "$HOME/settings/Displays.qml"
cat >"$HOME/shell.qml" <<'QML'
import QtQuick
import Quickshell
import "settings"
ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 700
        implicitHeight: 610
        color: "#222938"
        Displays {
            id: displays
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 48
            y: 24
            executable: Quickshell.env("HOSHIRA_TEST_BIN")
            onMessageChanged: if (message) console.log("RESULT", message)
        }
        Timer {
            property int step: 0
            interval: 300
            repeat: true
            running: true
            onTriggered: {
                if (displays.current && step === 0) {
                    displays.patch({scale:1.25});
                    displays.preview();
                    step++;
                } else if (displays.remaining && step === 1) {
                    displays.choose(false);
                    step++;
                } else if (!displays.dirty && step === 2) {
                    displays.patch({scale:1.25});
                    displays.preview();
                    step++;
                } else if (displays.remaining && step === 3) {
                    displays.choose(true);
                    step++;
                }
            }
        }
    }
}
QML
quickshell -p "$HOME/shell.qml" >"$HOME/shell.log" 2>&1 & shell=$!
until_ok grep -q 'Изменения сохранены' "$HOME/shell.log"
grep 'Прежняя конфигурация' "$HOME/shell.log"
if grep -E 'ERROR|ReferenceError|TypeError|Unable to assign|Binding loop|WARN.*qml' "$HOME/shell.log"; then exit 1; fi
grep -q 'scale 1.25' "$HOME/cfg/layout.kdl"
grep -q 'layout { gaps 10; }' "$HOME/cfg/layout.kdl.hoshira-backup"
niri validate -c "$NIRI_CONFIG"
"$HOSHIRA_TEST_BIN" displays list |jq -e '.plan.winit.scale==1.25'
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then
    niri msg action screenshot-screen --show-pointer false --path "$HOME/displays.png"
    until_ok test -s "$HOME/displays.png"
    cp "$HOME/displays.png" "$HOSHIRA_TEST_SHOTS/"
fi
echo "Displays: preview, automatic EOF rollback, UI cancel and confirmation OK"
if [[ ${HOSHIRA_TEST_HOTPLUG:-0} == 1 ]]; then
    kill "$shell" "$compositor"
    wait "$shell" || :
    wait "$compositor" || :
    unset NIRI_SOCKET
    export WAYLAND_DISPLAY=virtual
    NIRI_BACKEND=headless niri -c "$NIRI_CONFIG" >"$HOME/headless.log" 2>&1 & compositor=$!
    found_socket() { [[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]]; }
    until_ok found_socket
    export NIRI_SOCKET="$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock"
    export WAYLAND_DISPLAY=wayland-1
    niri msg --json outputs |jq -e 'has("HEADLESS-1")'
    cat > "$HOME/hotplug.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import "settings"
ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 700
        implicitHeight: 690
        color: "#222938"
        Displays {
            id: displays
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 48
            y: 24
            executable: Quickshell.env("HOSHIRA_TEST_BIN")
            onMessageChanged: if (message) console.log("RESULT", message)
        }
        IpcHandler {
            target: "monitorTest"
            function names():string {return displays.names.join(",")}
            function identify():void {displays.numbers()}
            function disable():void {displays.selected="TEST-2";displays.switchOutput(false);displays.preview()}
            function cancel():void {displays.choose(false)}
            function countdown():int {return displays.remaining}
        }
    }
}
QML
    sed -i '/id: page$/a function numbers():void {badges.identify()}' "$HOME/settings/Displays.qml"
    quickshell -p "$HOME/hotplug.qml" >"$HOME/hotplug.log" 2>&1 & shell=$!
    until_ok grep -q 'Configuration Loaded' "$HOME/hotplug.log"
    monitors() { quickshell ipc --pid "$shell" call monitorTest "$@"; }
    count_is() { [[ $(monitors names) == "$1" ]]; }
    until_ok count_is 'HEADLESS-1'
    niri msg create-virtual-output --name TEST-2 --width 1280 --height 720
    until_ok count_is 'HEADLESS-1,TEST-2'
    monitors identify
    both_numbered() { [[ $(niri msg layers |grep -c 'hoshira-display-id') == 2 ]]; }
    until_ok both_numbered
    countdown() { [[ $(monitors countdown) -gt 0 ]]; }
    monitors disable
    until_ok countdown
    "$HOSHIRA_TEST_BIN" displays list |jq -e '.plan|keys==["HEADLESS-1"]'
    monitors cancel
    restored() { "$HOSHIRA_TEST_BIN" displays list |jq -e '.plan|keys==["HEADLESS-1","TEST-2"]'; }
    until_ok restored
    until_ok count_is 'HEADLESS-1,TEST-2'
    if [[ -f /usr/lib/qt6/qml/org/kde/plasma/workspace/dbus/qmldir ]] && python3 -c 'import dbus' 2>/dev/null; then
        monitors disable
        until_ok countdown
        # Simulated PrepareForSleep on the private bus. No power command is run.
        python3 - <<'PYTHON'
import dbus,time
conn=dbus.SystemBus()
assert conn.request_name("org.freedesktop.login1")==1
for entering in (True,False):
    time.sleep(.25)
    msg=dbus.lowlevel.SignalMessage("/org/freedesktop/login1","org.freedesktop.login1.Manager","PrepareForSleep")
    msg.append(entering,signature='b')
    conn.send_message(msg)
    conn.flush()
PYTHON
        until_ok restored
        echo 'Displays: private sleep signal cancels preview OK'
    fi
    pair=$("$HOSHIRA_TEST_BIN" displays list |jq -c .plan)
    solo=$(jq -c 'del(.["TEST-2"])' <<<"$pair")
    change() { jq -cn --argjson before "$1" --argjson next "$2" '{before:$before,next:$next}'; }
    confirm() { "$HOSHIRA_TEST_BIN" displays preview "$(change "$1" "$2")" <<<confirm |jq -se '.[1].saved==true'; }
    confirm "$pair" "$solo"
    until_ok count_is HEADLESS-1
    grep -q '^    off$' "$HOME/cfg/layout.kdl"
    confirm "$solo" "$pair"
    until_ok count_is 'HEADLESS-1,TEST-2'
    niri msg remove-virtual-output TEST-2
    until_ok count_is HEADLESS-1
    if grep -E 'ERROR|ReferenceError|TypeError|Unable to assign|Binding loop|WARN.*qml' "$HOME/hotplug.log"; then exit 1; fi
    echo "Displays: virtual hotplug, identification, toggle and rollback OK"
fi
