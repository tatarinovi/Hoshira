#!/usr/bin/env bash
# Test only on a fresh headless compositor with a private Wayland socket.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    root=$(mktemp -d /tmp/hoshira-clipboard.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config
    export XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_SOCKET WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
    export QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=hoshira
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 5 35 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-clipboard.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
export HOSHIRA_TEST_BIN=$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")
echo 'hotkey-overlay { skip-at-startup; }' >"$HOME/config.kdl"
echo 'input { keyboard { xkb { layout "us,ru"; }; }; }' >>"$HOME/config.kdl"
NIRI_BACKEND=headless niri -c "$HOME/config.kdl" >"$HOME/niri.log" 2>&1 & compositor=$!
trap 'kill "$compositor" 2>/dev/null || true' EXIT
export WAYLAND_DISPLAY=wayland-1
for _ in {1..100}; do
    if [[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]]; then break; fi
    sleep .1
done
[[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]] || { cat "$HOME/niri.log"; exit 1; }
mkdir "$HOME"/{modules,services}
cp -r ui/{design,assets,i18n} "$HOME/"
cp ui/services/ClipboardService.qml "$HOME/services/"
cp ui/modules/ClipboardPanel.qml "$HOME/modules/"
cat >"$HOME/shell.qml" <<'QML'
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "services"
import "modules"
ShellRoot {
    ClipboardService {
        id: service
        onActiveChanged: if (tick.step >= 11 && !active) tick.restarted = true
        link: QtObject { property var preferences: ({clipboard_history:false}) }
        executable: Quickshell.env("HOSHIRA_TEST_BIN")
        onIssueChanged: if (issue) console.log("ISSUE", issue)
    }
    Process {
        id: owner
        stdinEnabled: true
        property int copied: 0
        property int stopped: 0
        command: [service.executable, "clipboard", "image", Quickshell.env("HOME") + "/assets/dusk.png"]
        stdout: SplitParser {
            onRead: text => {
                const reply=JSON.parse(text);
                if (!reply.ok || reply.rows !== undefined) {console.log("Owner error", reply.error?.message);Qt.exit(2);}
                if (reply.event==="copied") owner.copied++;
                if (reply.stopped) owner.stopped++;
            }
        }
    }
    FloatingWindow {
        visible: true
        implicitWidth: 920
        implicitHeight: 540
        color: "#222938"
        ClipboardPanel {
            id: panel
            x: 16; y: 30; width: 374; height: 382; sideSpace: 440
            clipboard: service
            shown: true
            onDismiss: tick.copied = true
        }
        TestCase {
            id: hover
            when: false
            function order() {
                const list = findChild(panel, "historyList");
                const search = findChild(panel, "historySearch");
                const row = id => ({id, mime:"text/plain", preview:"copy-"+id, time:1000, pinned:id === 4});
                // Even when timestamps tie, the worker sends the correct order.
                service.rows = Array.from({length:24}, (_,i) => row(24-i));
                tryVerify(() => list.count === 24 && list.atYBeginning);
                compare(panel.matches[0].id,24);
                compare(panel.matches[20].id,4);
                list.currentIndex = 22;
                list.positionViewAtEnd();
                tryVerify(() => !list.atYBeginning);
                panel.shown = false;
                panel.shown = true;
                tryVerify(() => list.currentIndex === 0 && list.atYBeginning);
                panel.filter = 1;
                search.text = "copy-4";
                compare(panel.matches.length,1);
                compare(panel.matches[0].id,4);
                panel.shown = false;
                panel.shown = true;
                tryVerify(() => panel.filter === 0 && !search.text && list.count === 24 && list.atYBeginning);
                list.positionViewAtEnd();
                tryVerify(() => !list.atYBeginning);
                service.rows = [row(25),...service.rows];
                tryVerify(() => list.currentIndex === 1 && list.itemAtIndex(1)?.modelData.id === 24);
                search.forceActiveFocus();
                keyClick(Qt.Key_Down);
                keyClick(Qt.Key_Down);
                compare(panel.selectedId,22);
                service.rows = [row(26),...service.rows];
                tryVerify(() => list.currentIndex === 4 && list.itemAtIndex(4)?.modelData.id === 22);
                service.rows = service.rows.map(r => r.id === 22 ? Object.assign({},r,{pinned:true}) : r);
                tryVerify(() => list.currentIndex === 4 && list.itemAtIndex(4)?.modelData.pinned);
                compare(panel.selectedId,22);
                service.rows = service.rows.filter(r => r.id !== 22);
                tryCompare(list,"currentIndex",-1);
                keyClick(Qt.Key_Return);
                verify(!service.copying);
                service.rows = [row(27),...service.rows];
                wait(50);
                compare(list.currentIndex,-1);
                keyClick(Qt.Key_Down);
                compare(panel.selectedId,27);
                search.text = "copy-4";
                tryVerify(() => list.currentIndex === 0 && panel.selectedId === 4);
                console.log("CLIPBOARD_ORDER_PASS");
            }
            function reopenDuringCopy() {
                tick.copied = false;
                panel.choose(1);
                // Reopen in this same JS turn, before the worker can reply.
                panel.shown = false;
                panel.shown = true;
                tryVerify(() => !service.copying && panel.matches[0]?.pinned);
                verify(!tick.copied, "late reply dismissed the new panel");
                console.log("CLIPBOARD_REOPEN_PASS");
            }
            function smart() {
                const actions = findChild(panel, "clipboardActions");
                actions.present(panel.matches[0], 56);
                tryVerify(() => actions.suggestion?.kind === "rgb");
                compare(actions.suggestion.value, "rgb(255, 0, 51)");
                compare(Quickshell.clipboardText, "#f03");
                findChild(panel, "applyClipboardAction").click();
                tryVerify(() => Quickshell.clipboardText === "rgb(255, 0, 51)");
                compare(panel.matches[0].preview, "#f03");
                actions.present(panel.matches[0], 56);
                tryVerify(() => actions.suggestion?.kind === "rgb");
                actions.close();
                console.log("CLIPBOARD_ACTION_PASS");
            }
            function exercise() {
                const list=findChild(panel,"historyList");
                const preview=findChild(panel,"clipboardImagePreview");
                tryVerify(() => !!list.itemAtIndex(0)?.picture,2000);
                const entry=list.itemAtIndex(0);
                verify(entry.picture.startsWith("file:///proc/"));
                mouseMove(entry,60,entry.height-18);
                wait(700);
                verify(!preview.visible);
                tryVerify(() => preview.visible,2000);
                verify(preview.paintedWidth>100 && preview.mapToItem(panel,0,0).x>panel.width);
                panel.previewLeft=true;
                wait(40);
                verify(preview.mapToItem(panel,preview.width,0).x<0);
                panel.previewLeft=false;
                mouseMove(panel,15,12);
                tryVerify(() => !preview.visible && !panel.enlarged);
                const actions=findChild(panel,"clipboardActions");
                panel.showActions();
                tryVerify(() => actions.visible && actions.row===null);
                panel.showActions();
                tryVerify(() => !actions.visible);
                mouseClick(entry,80,entry.height-18,Qt.RightButton);
                tryVerify(() => actions.visible && actions.row?.id===entry.modelData.id);
                actions.close();
                console.log("CLIPBOARD_PREVIEW_PASS");
            }
        }
        Timer {
            id: tick
            property int step: 0
            property bool restarted: false
            property bool copied: false
            property int ticks: 0
            property double pinnedTime: 0
            interval: 220
            repeat: true
            running: true
            onTriggered: {
                if (++ticks > 48) {console.log("Timeout", step);Qt.exit(1);return;}
                if (step === 0 && !service.active) Quickshell.clipboardText="skip-before";
                else if (step === 1) service.link.preferences = {clipboard_history:true};
                else if (step === 2 && service.ready && !service.rows.length) Quickshell.clipboardText="Пример №1";
                else if (step === 3 && service.rows[0]?.preview==="Пример №1") service.send({op:"pin",id:service.rows[0].id});
                else if (step === 4 && service.rows[0]?.pinned) Quickshell.clipboardText="Пример №2";
                else if (step === 5 && service.rows.length===2 && panel.matches[1]?.pinned &&
                        panel.matches[0]?.preview==="Пример №2" && Date.now() >= (panel.matches[1].time+1)*1000) {
                    pinnedTime = panel.matches[1].time;
                    stop();
                    hover.reopenDuringCopy();
                    panel.choose(0);
                    start();
                }
                else if (step === 6 && copied && Quickshell.clipboardText==="Пример №1" &&
                        panel.matches[0]?.pinned && panel.matches[0].time > pinnedTime) service.send({op:"pause",value:true});
                else if (step === 7 && service.paused) Quickshell.clipboardText="skip-paused";
                else if (step === 8 && service.rows.length===2) service.send({op:"pause",value:false});
                else if (step === 9 && !service.paused && service.rows.length===2) service.send({op:"remove",id:service.rows[0].id});
                else if (step === 10 && service.rows.length===1) service.send({op:"clear"});
                else if (step === 11 && !service.rows.length) service.send({op:"stop"});
                else if (step === 12 && service.ready && tick.restarted) owner.running=true;
                else if (step === 13 && owner.copied===1 && owner.running && panel.matches[0]?.mime==="image/png") {
                    stop();
                    hover.exercise();
                    Quickshell.clipboardText="replace-PNG";
                    start();
                }
                else if (step === 14 && owner.stopped===1 && !owner.running && Quickshell.clipboardText==="replace-PNG") owner.running=true;
                else if (step === 15 && owner.copied===2 && owner.running) owner.stdinEnabled=false;
                else if (step === 16 && owner.stopped===2 && !owner.running && service.rows.length===2 && service.rows[0].mime==="image/png") panel.choose(0);
                else if (step === 17 && service.rows.length===2 && service.rows[0].mime==="image/png") Quickshell.clipboardText="#f03";
                else if (step === 18 && service.rows[0]?.preview==="#f03") {
                    stop();
                    hover.smart();
                    hover.order();
                    service.link.preferences = {clipboard_history:false};
                    start();
                }
                else if (step === 19 && !service.active) {console.log("CLIPBOARD_PASS");Qt.exit(0);}
                else return;
                step++;
            }
        }
    }
}
QML
quickshell -p "$HOME/shell.qml" >"$HOME/shell.log" 2>&1 || { cat "$HOME/shell.log"; exit 1; }
if grep -E 'TypeError|ReferenceError|Unable to assign|Binding loop|ERROR|recursive rearrange|WARN scene' "$HOME/shell.log"; then exit 1; fi
grep CLIPBOARD_ORDER_PASS "$HOME/shell.log"
grep CLIPBOARD_REOPEN_PASS "$HOME/shell.log"
grep CLIPBOARD_ACTION_PASS "$HOME/shell.log"
grep CLIPBOARD_PREVIEW_PASS "$HOME/shell.log"
grep CLIPBOARD_PASS "$HOME/shell.log"
if "$HOSHIRA_TEST_BIN" clipboard image "$HOME/config.kdl"; then exit 1; fi


# No synthetic pointer movement. On map the compositor reports its centre.
cp -r ui "$HOME"
export NIRI_SOCKET="$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock"
"$HOSHIRA_TEST_BIN" core >"$HOME/core.log" 2>&1 & core=$!
trap 'kill "$core" "$compositor" 2>/dev/null || true' EXIT
for _ in {1..50}; do [[ -S "$XDG_RUNTIME_DIR/hoshira.sock" ]] && break; sleep .05; done
"$HOSHIRA_TEST_BIN" config set preferences '{"clipboard_history":true}' |jq -e .ok
sed -i '/target:"desktop"/a\        function selectFirst():void{cardLoader.item.choose(0)}' "$HOME/ui/layout/DesktopTools.qml"
sed -i '/target:"desktop"/a\        function reopen():bool{paste.restart();tools.requestClipboard();return !paste.running}' "$HOME/ui/layout/DesktopTools.qml"
sed -i '/target:"desktop"/a\        function info():string{return JSON.stringify([tools.output,tools.origin.x,tools.origin.y,card.x,card.y,overlay.width,overlay.height])}' "$HOME/ui/layout/DesktopTools.qml"
cat >"$HOME/ui/shell.qml" <<'QML'
import QtQuick
import Quickshell
import "services"
import "layout"
import Quickshell.Io
ShellRoot {
    CoreLink { id: core }
    Window {
        id: target
        visible: true
        width: 400; height: 150
        title: "Test paste target"
        TextInput {
            id: field
            anchors.fill: parent
            focus: true
        }
    }
    Window {
        id: other
        title: "Other window"
        visible: false
        width: 250; height: 100
        TextInput {id: second; anchors.fill: parent; focus: true}
    }
    IpcHandler {
        target: "test"
        function switchTarget():void {other.visible=true}
        function changed():bool {return second.text.length > 0}
        function copy():void {Quickshell.clipboardText="Hoshira-paste-123"}
        function value():string {return field.text}
    }
    ClockSource { id:clock; showSeconds:false }
    DesktopTools {id:tools;link:core;activeOutput:Quickshell.screens[0].name;timeSource:clock;weather:({});media:({})}
}
QML
quickshell -p "$HOME/ui" >"$HOME/log" 2>&1 & shell=$!
trap 'kill "$core" "$shell" "$compositor" 2>/dev/null || true' EXIT
info(){ quickshell ipc --pid "$shell" call desktop info; }
for _ in {1..50}; do if info >/dev/null 2>&1; then break; fi; sleep .1; done
quickshell ipc --pid "$shell" call test copy
sleep .25
niri msg --json focused-window | jq -e '.title=="Test paste target"'
quickshell ipc --pid "$shell" call desktop clipboard
sleep .45
info | jq -e '.[0]=="HEADLESS-1" and .[1]==.[5]/2 and .[2]==.[6]/2 and .[3]==.[1]+12 and .[4]==.[2]+12'
echo CLIPBOARD_POSITION_PASS
quickshell ipc --pid "$shell" call desktop selectFirst
for _ in {1..20};do
    if [[ $(quickshell ipc --pid "$shell" call test value) == Hoshira-paste-123 ]];then
        break
    fi
    sleep .05
done
test "$(quickshell ipc --pid "$shell" call test value)" = Hoshira-paste-123
echo CLIPBOARD_PASTE_PASS
niri msg action switch-layout next
quickshell ipc --pid "$shell" call desktop clipboard
sleep .35
quickshell ipc --pid "$shell" call desktop selectFirst
sleep .3
if [[ $(quickshell ipc --pid "$shell" call test value) != Hoshira-paste-123Hoshira-paste-123 ]];then
    tail -16 "$HOME/log"
    tail -10 "$HOME/niri.log"
    exit 1
fi
echo CLIPBOARD_RU_PASS
test "$(quickshell ipc --pid "$shell" call desktop reopen)" = true
echo CLIPBOARD_TIMER_CANCEL_PASS
sleep .35
quickshell ipc --pid "$shell" call test switchTarget
sleep .35
quickshell ipc --pid "$shell" call desktop selectFirst
sleep .3
niri msg --json focused-window | jq -e '.title=="Other window"'
test "$(quickshell ipc --pid "$shell" call test changed)" = false
echo CLIPBOARD_FOCUS_GUARD_PASS
