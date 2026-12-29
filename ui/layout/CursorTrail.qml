pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

PanelWindow { // qmllint disable uncreatable-type
    id: overlay
    required property var modelData
    required property CursorMotion motion
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hoshira-motion"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}
    color: "transparent"
    property bool paused: false
    onPausedChanged: if (paused) shown = false
    visible: !paused && motion.enabled && !!sprite && shown
    property bool shown: false
    property string sprite: ""
    property int hotX: 0
    property int hotY: 0
    property var points: []
    Connections {
        target: overlay.motion
        function onSprite(output: string, hotX: int, hotY: int, png: string) {
            if (overlay.modelData.name !== output) return;
            overlay.hotX = hotX;
            overlay.hotY = hotY;
            overlay.sprite = png;
        }
        function onPath(output: string, points: var) {
            if (overlay.paused || overlay.modelData.name !== output) return;
            overlay.points = points;
            overlay.shown = true;
            fade.stop();
            copies.opacity = 1;
            delay.restart();
            lifetime.restart();
        }
        function onEnabledChanged() {
            if (!overlay.motion.enabled) {
                lifetime.stop();
                overlay.shown = false;
                overlay.sprite = "";
                overlay.points = [];
            }
        }
    }
    Timer { id: lifetime; interval: 145; onTriggered: overlay.shown = false }
    Timer { id: delay; interval: 12; onTriggered: fade.restart() }
    NumberAnimation { id: fade; target: copies; property: "opacity"; to: 0; duration: 32 }
    Item {
        id: copies
        anchors.fill: parent
        Repeater {
            model: 14
            Image {
                required property int index
                readonly property int sample: 13 - index
                readonly property real ratio: Screen.devicePixelRatio
                visible: overlay.points.length > sample * 2 + 1
                source: overlay.sprite
                width: implicitWidth / ratio
                height: implicitHeight / ratio
                x: ((overlay.points[sample * 2] ?? 0) - overlay.hotX) / ratio
                y: ((overlay.points[sample * 2 + 1] ?? 0) - overlay.hotY) / ratio
                opacity: 0.17 * (1 - sample / 14)
            }
        }
    }
}
