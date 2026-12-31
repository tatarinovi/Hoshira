pragma ComponentBehavior: Bound
import "i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "design"
import "modules/naomi"
import "services"

// Standalone experiment: no core connection, shell reload or persistent state.
ShellRoot {
    NaomiPerch { id: perch; enabled: true }
    PanelWindow { // qmllint disable uncreatable-type
        id: surface
        readonly property var output: perch.display ?? Quickshell.screens[0] ?? null
        screen: output
        visible: !!output && !perch.fullscreen && !perch.overview
        color: "transparent"
        anchors { left: true; top: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "hoshira-naomi"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        property real zoom: 1
        property bool placed: false
        property point pin: Qt.point(0,0)
        property bool menu: false
        readonly property int sw: output?.width ?? 0
        readonly property int sh: output?.height ?? 0
        readonly property rect win: perch.windowRect
        readonly property int size: Math.round(Math.min(sh*0.52, sw*0.72, Math.max(246,Math.min(sh*0.29,440))*zoom))
        readonly property int padding: Math.round(size*0.137)
        implicitWidth: Math.max(242, Math.ceil(size*0.74))
        implicitHeight: size+padding+14
        readonly property bool perchFits: !placed && win.width > size*0.45
            && win.y > padding+actor.seatHeight+34
            && win.y+size-actor.seatHeight < sh-50
            && win.x+win.width > implicitWidth*0.67 && win.x+win.width < sw+1
        readonly property real cornerX: win.x+win.width - implicitWidth*0.5 - size*0.214
        readonly property real cornerY: win.y-actor.seatHeight-padding
        readonly property real seatMix: perchFits ? actor.sit : 0
        readonly property real left: placed ? pin.x : cornerX*seatMix+(sw-implicitWidth)*(1-seatMix)
        readonly property real top: placed ? pin.y : cornerY*seatMix+(sh-implicitHeight-56)*(1-seatMix)
        readonly property int px: Math.round(Math.max(0,Math.min(sw-implicitWidth,left)))
        readonly property int py: Math.round(Math.max(0,Math.min(sh-implicitHeight,top)))
        // qmllint disable missing-property
        margins.left: px
        margins.top: py
        // qmllint enable missing-property
        onOutputChanged: { placed = false; menu = false; }
        onVisibleChanged: if (!visible) { menu = false; actor.leave(); }

        // Small input islands leave the surrounding applications clickable.
        component Hit: Region {
            required property real u
            required property real v
            required property real w
            required property real h
            x: Math.round(actor.x + actor.width*u)
            y: Math.round(actor.y + actor.height*v)
            width: Math.round(actor.width*w)
            height: Math.round(actor.height*h)
            radius: Math.round(Math.min(width,height)*0.4)
        }
        mask: Region {
            Hit { u: 0.355; v: 0.009 + actor.sit*0.03; w: 0.29; h: 0.157 }
            Hit { u: 0.31; v: 0.16 + actor.sit*0.03; w: 0.38; h: 0.32 }
            Hit { u: 0.335; v: 0.46 + actor.sit*0.03; w: 0.145; h: 0.22 }
            Hit { u: 0.525; v: 0.46 + actor.sit*0.03; w: 0.145; h: 0.22 }
            Hit { u: 0.259; v: 0.68 + actor.sit*0.02; w: 0.115; h: 0.29 - actor.sit*0.095 }
            Hit { u: 0.626; v: 0.68 + actor.sit*0.02; w: 0.115; h: 0.29 - actor.sit*0.095 }
            Region { x: actions.x; y: actions.y; width: surface.menu ? actions.width : 0; height: actions.height; radius: 15 }
        }

        function switchPose(): void {
            menu = false;
            actor.seated = !actor.seated;
        }
        NaomiFigure {
            id: actor
            x: (surface.implicitWidth-width)/2
            y: surface.padding
            height: surface.size
            playing: surface.visible
            onSill: surface.perchFits && sit > 0.001
            carried: pointer.moving
        }

        MouseArea {
            id: pointer
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            hoverEnabled: true
            property point origin
            property point offset
            property bool moving: false
            property bool petting: false
            function aim(mx: real, my: real): void {
                if (!surface.menu) actor.pointAt(mx-actor.x, my-actor.y);
            }
            onEntered: aim(mouseX,mouseY)
            onExited: actor.leave()
            onPressed: event => {
                moving = false;
                petting = actor.headAt(event.x-actor.x,event.y-actor.y);
                origin = Qt.point(surface.px+event.x,surface.py+event.y);
                offset = Qt.point(event.x,event.y);
            }
            onPositionChanged: event => {
                if (!petting && (pressedButtons & Qt.LeftButton)) {
                    const x = surface.px + event.x, y = surface.py + event.y;
                    if (!moving && Math.hypot(x-origin.x,y-origin.y) > 8) {
                        moving = true;
                        surface.menu = false;
                    }
                    if (moving) {
                        surface.pin = Qt.point(x-offset.x,y-offset.y);
                        surface.placed = true;
                    }
                }
                aim(event.x,event.y);
            }
            onCanceled: moving = false
            onReleased: event => {
                if (moving) { moving = false; return; }
                if (event.button === Qt.RightButton) surface.menu = !surface.menu;
                else if (surface.menu) surface.menu = false;
                else if (petting) {
                    if (actor.affection < 0.05) actor.greet();
                }
                else surface.switchPose();
            }
            onWheel: event => {
                surface.zoom = Math.min(1.65,Math.max(0.65,surface.zoom+event.angleDelta.y/1200));
            }
        }
        Rectangle {
            id: actions
            visible: surface.menu
            width: controls.width+10
            height: 36
            x: Math.round((surface.implicitWidth-width)/2)
            y: surface.padding-34
            radius: 17
            color: Qt.alpha(Tokens.panel, 0.97)
            Row {
                id: controls
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: [actor.seated ? Tr.t("naomi.stand") : Tr.t("naomi.sit"), Tr.t("naomi.place"), Tr.t("common.close")]
                    Rectangle {
                        id: action
                        required property string modelData
                        required property int index
                        width: label.implicitWidth+16
                        height: 28
                        radius: 13
                        color: tap.containsMouse ? Tokens.hover : "transparent"
                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: action.modelData
                            color: Tokens.text
                            font.family: Tokens.uiFont
                            font.pixelSize: 13
                        }
                        MouseArea {
                            id: tap
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                surface.menu = false;
                                if (action.index === 0) surface.switchPose();
                                else if (action.index === 1) { surface.placed = false; surface.zoom = 1; }
                                else Qt.quit();
                            }
                        }
                    }
                }
            }
        }
        Timer {
            interval: 6500
            running: surface.menu && !pointer.containsMouse
            onTriggered: surface.menu = false
        }
    }
    IpcHandler {
        target: "naomi"
        function toggle(): void { surface.switchPose(); }
        function close(): void { Qt.quit(); }
        function status(): string {
            return JSON.stringify({visible:surface.visible, ready:actor.ready, seated:actor.seated,
                onSill:actor.onSill && !actor.transitioning, x:surface.px, y:surface.py, size:surface.size});
        }
    }
}
