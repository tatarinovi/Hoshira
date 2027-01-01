#!/usr/bin/env bash
# Independent visual regression: a moving bottom-layer marker is the positive control.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    root=$(mktemp -d /tmp/hoshira-widget-test.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config
    export XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_SOCKET WAYLAND_DISPLAY NIRI_SOCKET UMBRIEL_SOCKET SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME XDG_SESSION_DESKTOP
    export QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=hoshira
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 5 45 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-widget-test.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
cat > "$HOME/config.kdl" <<KDL
include "$PWD/integrations/niri/hoshira.kdl"
hotkey-overlay { skip-at-startup; }
animations { workspace-switch { duration-ms 1600; curve "linear"; }; }
workspace "first"
workspace "second"
KDL
niri validate -c "$HOME/config.kdl"
kwin_wayland --virtual --width 1366 --height 768 --socket virtual >"$HOME/kwin.log" 2>&1 & kwin=$!
trap 'kill "${shell:-}" "${compositor:-}" "$kwin" 2>/dev/null || true' EXIT
until_ok() {
    for _ in {1..100}; do if "$@"; then return; fi; sleep .1; done
    tail -20 "$HOME"/*.log >&2
    exit 1
}
until_ok test -S "$XDG_RUNTIME_DIR/virtual"
WAYLAND_DISPLAY=virtual niri -c "$HOME/config.kdl" >"$HOME/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1
export NIRI_SOCKET="$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock"
until_ok test -S "$NIRI_SOCKET"
cp -r ui "$HOME/"
cat >"$HOME/ui/shell.qml" <<'QML'
import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "services"
import "layout"
ShellRoot {
    CoreLink {
        id: core
        preferences: ({widgets:{winit:[
            {kind:"note", text:"Неподвижная заметка\n".repeat(12), x:0, y:0, width:260, height:158, opacity:94},
            {kind:"music", text:"", x:0, y:600, width:310, height:158, opacity:94},
            {kind:"scene",face:"turntable",x:1000,y:0,width:480,height:180,opacity:80}
        ]}})
    }
    ClockSource {id:clock;showSeconds:false}
    QtObject {
        id: player
        property string trackTitle:"Test"
        property int clicked:0
        property bool canGoPrevious:true
        property bool canGoNext:true
        property bool canTogglePlaying:true
        function previous(){clicked+=1}
        function togglePlaying(){clicked+=10}
        function next(){clicked+=100}
    }
    DesktopTools {id:tools;link:core;activeOutput:"winit";timeSource:clock;weather:({});media:({player:player,playing:false})}
    DesktopWindow {id:bg;link:core;tools:tools;display:Quickshell.screens[0];primary:true;wallpaper:"";blurRadius:0}
    WidgetWindow {id:input;display:Quickshell.screens[0];board:bg.board;tools:tools}
    PanelWindow {
        anchors {right:true;top:true}
        implicitWidth:96;implicitHeight:96
        WlrLayershell.layer:WlrLayer.Bottom
        exclusionMode:ExclusionMode.Ignore
        color:"#ff0055"
    }
    TestCase {
        id: clicks
        when:false
        function testInputs(){
            const layer=input.contentItem;
            const note=input.controlAt(80,125);
            if(!note || note.contentY!==0)return "no note";
            mouseWheel(layer,80,125,0,-120);
            if(note.contentY<=0)return "wheel";
            for(let x=127;x<219;x+=43) {
                for(let y=270;y<bg.height-50;y+=5) {
                    const control=input.controlAt(x,y);
                    if(control && control.click){mouseClick(layer,x,y,Qt.LeftButton);break;}
                }
            }
            if(player.clicked!==111)return "transport:"+player.clicked;
            mouseMove(layer,bg.width-100,122);
            wait(50);
            const toggle=findChild(bg.board,"sceneControl-1");
            if (!toggle || !toggle.visible) return "scene hover";
            const pos=toggle.mapToItem(bg.contentItem,toggle.width/2,toggle.height/2);
            mouseClick(layer,pos.x,pos.y,Qt.LeftButton);
            if (player.clicked!==121) return "scene click:"+player.clicked;
            mouseMove(layer,80,125);
            if (bg.board.hoveredScene!==-1) return "scene leave";
            mouseClick(layer,80,125,Qt.RightButton);
            if(!tools.widgetMenu || tools.widgetIndex!==0)return "note menu";
            tools.page="";
            mouseClick(layer,8,8,Qt.RightButton);
            if(tools.widgetMenu || tools.page!=="tools")return "blank menu";
            tools.page="";
            return "OK";
        }
    }
    IpcHandler {
        target:"board"
        function inputs():string {return clicks.testInputs();}
        function ready():bool {return !!input.cardAt(80,125);}
    }
}
QML
quickshell -p "$HOME/ui" >"$HOME/shell.log" 2>&1 & shell=$!
call(){ quickshell ipc --pid "$shell" call board "$@"; }
ready(){ [[ $(call ready 2>/dev/null) == true ]]; }
until_ok ready
niri msg layers | grep -q 'Namespace: "hoshira-widgets"'
capture(){
    niri msg action screenshot-screen --show-pointer false --path "$HOME/$1.png"
    until_ok test -s "$HOME/$1.png"
    if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then cp "$HOME/$1.png" "$HOSHIRA_TEST_SHOTS/";fi
}
sleep 1
capture widgets-before
niri msg action focus-workspace 2
sleep .55
capture widgets-during
sleep 1.5
capture widgets-after
hash(){
    ffmpeg -v error -i "$HOME/widgets-$1.png" -vf "crop=$2" -frames:v 1 -f md5 -
}
note=260:158:16:72
marker=80:80:iw-80:0
[[ $(hash before "$marker") != "$(hash during "$marker")" ]]
[[ $(hash before "$note") == "$(hash during "$note")" ]]
[[ $(hash before "$note") == "$(hash after "$note")" ]]
[[ $(hash before "$marker") == "$(hash after "$marker")" ]]
result=$(call inputs)
if [[ $result != OK ]]; then echo "$result";tail -20 "$HOME/shell.log";exit 1;fi
if grep -E 'TypeError|ReferenceError|Unable to assign|Binding loop|ERROR|recursive rearrange' "$HOME/shell.log";then exit 1;fi
echo 'WIDGET_BACKDROP_PASS'
