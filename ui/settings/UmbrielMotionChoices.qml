pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: row
    required property string title
    required property var options
    required property string current
    property bool canReset: false
    signal chosen(string value)
    signal reset()
    Layout.fillWidth: true
    spacing: 6

    RowLayout {
        visible: !!row.title
        PageText {
            Layout.fillWidth: true
            text: row.title
            color: Tokens.text
            font.pixelSize: Tokens.body
            wrapMode: Text.Wrap
        }
        ResetButton {
            objectName: row.objectName + "-reset"
            field: row.title
            hint: Tr.t("umbrielMotionChoices.removeValue")
            enabled: row.canReset
            onClicked: row.reset()
        }
    }
    Flow {
        id: buttons
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: row.options
            ActionButton {
                required property var modelData
                objectName: row.objectName + "-" + modelData[0]
                width: Math.min(implicitWidth, buttons.width)
                text: modelData[1]
                Accessible.name: row.title ? row.title + " · " + text : text
                selected: row.current === modelData[0]
                onClicked: row.chosen(modelData[0])
            }
        }
    }
}
