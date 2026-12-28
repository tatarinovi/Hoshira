pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: track
    required property var step
    readonly property bool counted: !!step?.total
    property bool reducedMotion: Tokens.reducedMotion
    implicitHeight: 6
    radius: height / 2
    color: Qt.alpha(Tokens.accent, 0.17)
    Rectangle {
        objectName: "upgradeFill"
        property real portion: track.counted ? track.step.current / track.step.total : 0
        width: track.width * portion
        height: track.height
        radius: track.radius
        color: Tokens.accent
        visible: track.counted
        Behavior on portion {
            enabled: track.counted && !track.reducedMotion
            NumberAnimation { duration: Tokens.fade; easing.type: Easing.OutQuad }
        }
    }
    Rectangle {
        visible: !track.counted
        width: track.width * 0.28
        height: track.height
        radius: track.radius
        color: Tokens.accent
        property real fraction: 0
        x: (track.width - width) * (track.reducedMotion ? 0.5 : fraction)
        SequentialAnimation on fraction {
            running: !!track.step && track.visible && !track.counted && !track.reducedMotion
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: 1; duration: 880; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1; to: 0; duration: 880; easing.type: Easing.InOutSine }
        }
    }
}
