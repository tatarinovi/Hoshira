pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

Rectangle {
    id: tile
    required property LiveActivities live
    required property string activityKey
    required property bool reducedMotion
    signal activate(string key)
    objectName: "activityTile:" + activityKey
    readonly property var info: live.describe(activityKey)
    readonly property bool recording: activityKey === "record"
    readonly property color tint: recording ? Tokens.warning : Tokens.accent
    readonly property int inset: width >= 300 ? 14 : 9
    radius: Tokens.expressive ? Tokens.corner(22) : Tokens.radius
    color: Tokens.expressive ? Tokens.surfaceHigh : Tokens.surface

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: tile.inset
        anchors.rightMargin: tile.inset
        spacing: tile.width >= 300 ? 12 : 7
        Glyph {
            objectName: "activityIcon"
            kind: tile.info.icon
            size: 22
            ink: tile.recording ? tile.tint : Tokens.text
        }
        ColumnLayout {
            objectName: "activityCopy"
            Layout.fillWidth: true
            spacing: 3
            IslandLabel {
                objectName: "activityTitle"
                Layout.fillWidth: true
                text: tile.info.title
                font.pixelSize: Tokens.body
                font.weight: Font.DemiBold
                lineHeight: 1
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }
            IslandLabel {
                Layout.fillWidth: true
                text: tile.info.detail
                font.pixelSize: Tokens.caption
                color: Tokens.muted
                lineHeight: 1
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }
            UpdateProgress {
                Layout.fillWidth: true
                Layout.preferredHeight: 3
                visible: !!step
                step: tile.info.step
                reducedMotion: tile.reducedMotion
            }
        }
        IslandLabel {
            objectName: "activityCounter"
            visible: !!text
            text: tile.info.value
            lineHeight: 1
            font.family: Tokens.numberFont
            font.pixelSize: Tokens.body
            font.weight: Font.DemiBold
            font.features: ({"tnum": 1})
            wrapMode: Text.NoWrap
            color: tile.recording ? Tokens.text : Tokens.accent
        }
        Row {
            id: wave
            visible: tile.activityKey === "assistant" && tile.live.answering && tile.width >= 300
            spacing: 2
            Repeater {
                model: wave.visible ? [5, 11, 7, 13, 5] : []
                Rectangle {
                    required property int modelData
                    y: Math.floor((13 - height) / 2)
                    width: 2
                    height: modelData
                    radius: 1
                    color: Tokens.accent
                }
            }
        }
        Item {
            implicitWidth: tile.recording ? 34 : 18
            implicitHeight: 34
            Glyph {
                visible: !tile.recording
                anchors.centerIn: parent
                kind: tile.activityKey === "kitty" ? "close" : "next"
                size: 17
            }
        }
    }

    // Opening a page is safe across the whole tile. Only the stop button ends a capture.
    AbstractButton {
        id: action
        objectName: tile.recording ? "activityAction" : "activityAction:" + tile.activityKey
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: tile.recording ? tile.inset : 0
        width: tile.recording ? 34 : tile.width
        height: tile.recording ? 34 : tile.height
        hoverEnabled: true
        Accessible.name: tile.recording ? Tr.t("common.stopRecording") : tile.activityKey === "kitty" ? Tr.t("activityTile.hideKitty") : Tr.t("common.openPrefix") + tile.info.title
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: HoverFill {
            radius: tile.recording ? Math.min(10, Tokens.radius) : tile.radius
            targetColor: tile.recording ? Qt.alpha(tile.tint, action.hovered || action.visualFocus ? 0.24 : 0.12)
                : action.hovered || action.visualFocus ? Tokens.hover : "transparent"
            Rectangle {
                visible: tile.recording
                anchors.centerIn: parent
                width: 12
                height: width
                radius: 3
                color: tile.tint
            }
        }
        property string pressedKey
        onPressed: pressedKey = tile.activityKey
        onClicked: if (pressedKey === tile.activityKey && tile.live.keys.includes(pressedKey)) tile.activate(pressedKey)
    }
}
