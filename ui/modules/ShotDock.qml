pragma ComponentBehavior: Bound
import QtQuick
import "../design"
import "../i18n/Tr.js" as Tr

PopupSurface {
    id: dock
    property bool multiple: false
    property string output: ""
    signal full()
    signal allScreens()
    signal pick()
    signal dismiss()

    implicitWidth: actions.implicitWidth + 12
    implicitHeight: actions.implicitHeight + 12
    color: Tokens.glass
    radius: Math.min(height / 2, Tokens.radius + 6)

    // Leave the seams between buttons out of the selection underneath.
    MouseArea { anchors.fill: parent; hoverEnabled: true }
    HoverHandler { id: pointer }

    component Tool: ActionButton {
        id: tool
        required property string symbol
        readonly property bool highlighted: hovered || (visualFocus && !pointer.hovered)
        readonly property color ink: highlighted ? Tokens.accentInk : Tokens.text
        implicitWidth: 36
        implicitHeight: 36
        padding: 0
        leftPadding: 0
        rightPadding: 0
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) click(); }
        background: Rectangle {
            radius: Math.min(Tokens.radius, 11)
            color: tool.down ? Qt.tint(Tokens.accent, Qt.alpha(Tokens.accentInk, 0.15)) : Tokens.accent
            opacity: tool.highlighted ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
        }
        contentItem: Item {
            Row {
                anchors.centerIn: parent
                Repeater {
                    model: tool.symbol === "monitor" ? 2 : 1
                    Glyph {
                        kind: tool.symbol
                        ink: tool.ink
                        size: tool.symbol === "monitor" ? 15 : 19
                        stroke: tool.symbol === "monitor" ? 2.3 : 1.85
                        Behavior on ink { ColorAnimation { duration: Tokens.fade } }
                    }
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: tool.visualFocus && !tool.highlighted
            radius: Math.min(Tokens.radius, 11)
            color: "transparent"
            border.color: Tokens.focusRing
        }
        Hint { showing: tool.highlighted && !tool.down; text: tool.text }
    }

    Row {
        id: actions
        anchors.centerIn: parent
        spacing: 4
        Tool {
            objectName: "shotScreen"
            symbol: "shot_screen"
            text: Tr.t("common.wholeScreen") + (dock.multiple && dock.output ? " (" + dock.output + ")" : "") + " · F"
            onClicked: dock.full()
        }
        Tool {
            objectName: "shotAllScreens"
            visible: dock.multiple
            symbol: "monitor"
            text: Tr.t("common.allMonitors") + " · Shift+F"
            onClicked: dock.allScreens()
        }
        Tool {
            objectName: "shotDropper"
            symbol: "shot_dropper"
            text: Tr.t("common.eyedropper")
            onClicked: dock.pick()
        }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 20; color: Tokens.divider }
        Tool {
            objectName: "shotDismiss"
            symbol: "close"
            text: Tr.t("shotEditor.closeEsc")
            onClicked: dock.dismiss()
        }
    }
}
