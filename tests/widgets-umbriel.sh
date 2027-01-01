#!/usr/bin/env bash
# Render the shared board on two real Wayland surfaces, including an empty output.
set -euo pipefail
if [[ ${1:-} != --private ]]; then
    exec env -i PATH="$PATH" LANG=C.UTF-8 bash "$0" --private
fi
export XDG_CURRENT_DESKTOP=Umbriel QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
source tests/umbriel-headless.inc <<'CONF'
[output.HEADLESS-1]
mode="1280x720@60"
[output.HEADLESS-2]
mode="1920x1080@60"
scale=1.5
CONF
cp -r ui "$tmp/"
cat > "$tmp/ui/test.qml" <<'QML'
import QtQuick
import Quickshell
import "modules/desktop"
ShellRoot {
    id: root
    property int checked: 0
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { left:true; right:true; top:true; bottom:true }
            exclusionMode: ExclusionMode.Ignore
            WidgetBoard {
                id: board
                anchors.fill:parent
                anchors.margins:16
                anchors.topMargin:72
                anchors.bottomMargin:72
                clock: null
                weather: null
                media: null
                items: []
            }
            Timer {
                interval: 400
                running: true
                onTriggered: {
                    if (win.width!==1280 || win.height!==720 || board.childAt(10,10)) return Qt.exit(1);
                    const layer={kind:"note", text:"", x:1000,y:1000,width:260,height:140,opacity:80};
                    board.items=[layer];
                    const card=board.childAt(board.width-8,board.height-8);
                    if (!card || card.x+card.width!==board.width || card.y+card.height!==board.height) return Qt.exit(1);
                    board.foreground=Qt.resolvedUrl("assets/dusk.png");
                    board.items=[Object.assign({},layer,{behind_object:true})];
                    if (board.depth(0)>=board.depth(-1) || board.cardAt(board.width-8,board.height-8)!==card) return Qt.exit(1);
                    if (board.cardAt(10,10)) return Qt.exit(1);
                    board.items=[Object.assign({},layer,{hidden:true,behind_object:true})];
                    if (board.childAt(board.width-8,board.height-8)) return Qt.exit(1);
                    console.log("WIDGET_OUTPUT_PASS",win.modelData.name,win.width,win.height);
                    if (++root.checked===2) Qt.quit();
                }
            }
        }
    }
}
QML
timeout 10 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/widgets.log"
grep -q "WIDGET_OUTPUT_PASS HEADLESS-1" "$tmp/widgets.log"
grep -q "WIDGET_OUTPUT_PASS HEADLESS-2" "$tmp/widgets.log"
! grep -E 'ERROR qml|TypeError|ReferenceError|Binding loop' "$tmp/widgets.log"
