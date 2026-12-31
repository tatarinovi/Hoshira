pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "UmbrielDisplayPlan.js" as Plan

Rectangle {
    id: canvas
    required property var screens
    required property var connectors
    required property string selected
    required property string primary
    signal chosen(string name)
    signal dropped(string name, var position)

    Layout.fillWidth: true
    implicitHeight: screens.length > 1 ? 192 : 144
    color: Tokens.surface
    radius: Tokens.radius
    clip: true
    readonly property real leftEdge: screens.length ? Math.min(...screens.map(r => r.x)) : 0
    readonly property real topEdge: screens.length ? Math.min(...screens.map(r => r.y)) : 0
    readonly property real wide: Math.max(1, ...screens.map(r => r.right - leftEdge))
    readonly property real tall: Math.max(1, ...screens.map(r => r.bottom - topEdge))
    readonly property real factor: Math.max(0.0001, Math.min((width-32)/wide, (height-32)/tall))

    Repeater {
        model: canvas.screens.length
        Rectangle {
            id: monitor
            required property int index
            readonly property var box: canvas.screens[index] ?? ({x:0, y:0, w:0, h:0, name:""})
            readonly property bool chosen: canvas.selected === box.name
            readonly property bool overlap: canvas.screens.some(s => s.name !== box.name && Plan.overlaps(s,box))
            x: (canvas.width - canvas.wide * canvas.factor)/2 + (box.x-canvas.leftEdge)*canvas.factor + drag.delta.x + 2
            y: (canvas.height - canvas.tall * canvas.factor)/2 + (box.y-canvas.topEdge)*canvas.factor + drag.delta.y + 2
            width: Math.max(4,box.w*canvas.factor - 4)
            height: Math.max(4,box.h*canvas.factor - 4)
            radius: Math.min(Tokens.radius,width/4,height/4)
            border.color: overlap ? Tokens.warning : chosen ? Tokens.accent : Tokens.divider
            color: chosen ? Tokens.panelSelection : drag.containsMouse ? Tokens.hover : Tokens.surface
            z: chosen ? 1 : 0
            clip: true
            Column {
                anchors.centerIn: parent
                width: Math.max(0,parent.width-12)
                spacing: 4
                PageText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.family: Tokens.numberFont
                    font.pixelSize: 24
                    color: monitor.chosen ? Tokens.accent : Tokens.text
                    text: canvas.connectors.indexOf(monitor.box.name) + 1
                }
                PageText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: monitor.height > 60
                    text: monitor.box.name + (monitor.box.name === canvas.primary ? Tr.t("common.primary") : "")
                }
                PageText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: monitor.height > 89
                    text: monitor.box.w + " × " + monitor.box.h
                    font.family: Tokens.numberFont
                }
            }
            MouseArea {
                id: drag
                objectName: "screen-" + monitor.box.name
                property point start
                property point delta
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: canvas.screens.length === 1 ? Qt.PointingHandCursor
                             : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: mouse => {
                    canvas.chosen(monitor.box.name);
                    start = mapToItem(canvas,mouse.x,mouse.y);
                }
                onPositionChanged: mouse => {
                    if (!pressed || canvas.screens.length < 2) return;
                    const p = mapToItem(canvas,mouse.x,mouse.y);
                    delta = Qt.point(p.x-start.x,p.y-start.y);
                }
                onReleased: {
                    if (Math.hypot(delta.x,delta.y) > 3) {
                        const others = canvas.screens.filter(s => s.name !== monitor.box.name);
                        canvas.dropped(monitor.box.name, Plan.snapped(monitor.box,others,
                            delta.x/canvas.factor,delta.y/canvas.factor,9/canvas.factor));
                    }
                    delta = Qt.point(0,0);
                }
                onCanceled: delta = Qt.point(0,0)
            }
        }
    }
}
