pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

GridLayout {
    id: presets
    required property real current
    signal chosen(int percent)
    Layout.fillWidth: true
    columns: width < 500 ? 2 : 4
    columnSpacing: 8
    rowSpacing: 8
    Repeater {
        model: [[0, Tr.t("common.withoutMotion")], [65, Tr.t("common.fast")], [100, Tr.t("common.normal")], [145, Tr.t("common.smooth")]]
        ActionButton {
            id: button
            required property var modelData
            readonly property int percent: modelData[0]
            objectName: "preset-" + percent
            text: modelData[1]
            Layout.fillWidth: true
            Layout.preferredWidth: 100
            implicitHeight: 92
            selected: presets.current === percent
            onClicked: presets.chosen(percent)
            contentItem: Column {
                spacing: 4
                Item {
                    width: parent.width
                    height: 54
                    Rectangle {
                        width: parent.width * 0.54
                        height: 29
                        y: 9
                        x: parent.width * 0.13
                        radius: 5
                        color: Tokens.track
                    }
                    Rectangle {
                        id: sample
                        width: parent.width * 0.54
                        height: 29
                        y: 16
                        x: (parent.width - width) * travel
                        property real travel: 0.72
                        radius: 5
                        color: Tokens.accent
                        Rectangle { x: 6; y: 7; width: parent.width * 0.44; height: 3; radius: 1.5; color: Tokens.accentInk }
                        Rectangle { x: 6; y: 15; width: parent.width * 0.64; height: 3; radius: 1.5; color: Qt.alpha(Tokens.accentInk, 0.5) }
                        SequentialAnimation {
                            running: (button.hovered || button.visualFocus) && button.percent > 0 && !Tokens.reducedMotion
                            NumberAnimation { target: sample; property: "travel"; to: 0.08; duration: 3 * button.percent; easing.type: Easing.OutCubic }
                            NumberAnimation { target: sample; property: "travel"; to: 0.72; duration: 3 * button.percent; easing.type: Easing.OutCubic }
                            onStopped: sample.travel = 0.72
                        }
                    }
                }
                PageText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    color: button.selected ? Tokens.accent : Tokens.text
                    text: button.text
                }
            }
        }
    }
}
