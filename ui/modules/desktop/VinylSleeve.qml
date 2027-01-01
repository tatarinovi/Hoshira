// Trendorin/yami v4.0.1 shell/src/cover.rs draw/extra and scene.rs out.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../island"

Item {
    id: sleeve
    property color accent: Tokens.accent
    required property bool playing
    required property url picture
    readonly property real side: Math.min(height, width / 1.4)
    property real reveal: playing ? 1 : 0
    Behavior on reveal {
        NumberAnimation { duration: Tokens.revealMotion; easing.type: Easing.OutCubic }
    }
    Rectangle {
        objectName: "vinylDisc"
        width: sleeve.side * 0.94
        height: width
        anchors.verticalCenter: parent.verticalCenter
        x: sleeve.side * (0.03 + 0.43 * sleeve.reveal)
        radius: width / 2
        color: "#11121a"
        border.color: Qt.alpha(Tokens.muted, 0.36)
        Repeater {
            model: Math.min(10, Math.floor(sleeve.side / 10))
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: parent.width * 0.92 - 5 * index
                height: width
                radius: width / 2
                color: "transparent"
                border.color: Qt.alpha("white", index % 3 ? 0.09 : 0.16)
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.38
            height: width
            radius: width / 2
            color: sleeve.accent
            Rectangle { anchors.centerIn: parent; width: parent.width * .16; height: width; radius: width / 2; color: Tokens.accentInk }
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: sleeve.side
        height: width
        color: Tokens.container
        clip: true
        Glyph { anchors.centerIn: parent; kind: "music"; size: Math.round(parent.width * .44); ink: sleeve.accent; visible: !cover.ready }
        AlbumArt {
            id: cover
            anchors.fill: parent
            requestedSource: sleeve.picture
            visible: ready
        }
    }
}
