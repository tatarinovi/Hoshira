// Adapted from Trendorin/yami 4.0.1 shell/src/scene.rs turntable and cover.rs record.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../island"

Item {
    id: deck
    required property bool playing
    required property bool preview
    required property url picture
    required property real progress
    readonly property real side: Math.min(height, width / 1.2)
    readonly property bool animate: visible && !preview && !Tokens.reducedMotion

    Rectangle {
        id: record
        anchors.verticalCenter: parent.verticalCenter
        width: deck.side
        height: width
        radius: width / 2
        color: "#11121a"
        border.color: Qt.alpha(Tokens.muted, 0.35)
        Repeater {
            model: Math.max(0, Math.min(14, Math.floor(record.width / 10)))
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: record.width - 10 - index * 5
                height: width
                radius: width / 2
                color: "transparent"
                border.color: Qt.alpha("white", index % 3 ? 0.09 : 0.17)
            }
        }
        YandexArtwork {
            id: label
            anchors.centerIn: parent
            width: parent.width * 0.44
            height: width
            round: true
            picture: deck.picture
            RotationAnimator on rotation {
                running: deck.animate && deck.playing && label.ready
                from: 0
                to: 360
                duration: 12000
                loops: Animation.Infinite
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.055
            height: width
            radius: width / 2
            color: Tokens.container
        }
    }

    // The stylus moves towards the label along the outer grooves during playback.
    Item {
        x: deck.side * 1.09
        y: deck.side / 8
        Rectangle {
            objectName: "sceneArm"
            width: Math.max(2, deck.side / 46)
            height: deck.side * 0.66
            x: -width / 2
            transformOrigin: Item.Top
            rotation: deck.playing ? 17 + deck.progress * 21 : 2
            color: Tokens.muted
            Behavior on rotation {
                enabled: deck.animate
                NumberAnimation { duration: Tokens.spatialDefault; easing.type: Easing.OutCubic }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: parent.width * 3
                height: parent.width * 6
                radius: width / 3
                color: Tokens.accent
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: deck.side * 0.14
            height: width
            radius: width / 2
            color: Tokens.container
            border.color: Tokens.muted
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.4
                height: width
                radius: width / 2
                color: Tokens.accent
            }
        }
    }
}
