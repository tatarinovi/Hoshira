pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

RowLayout {
    id: row
    required property string title
    required property var choices
    required property var current
    required property var original
    signal edited(var value)
    Layout.fillWidth: true
    spacing: 6
    PageText {
        text: row.title
        Layout.preferredWidth: 160
        Layout.minimumWidth: 100
        font.pixelSize: Tokens.body
        color: Tokens.text
        wrapMode: Text.Wrap
    }
    Repeater {
        model: row.choices
        ActionButton {
            required property var modelData
            text: modelData[1]
            Accessible.name: row.title + " · " + text
            Layout.fillWidth: true
            Layout.minimumWidth: 55
            selected: row.current === modelData[0]
            onClicked: row.edited(modelData[0])
        }
    }
    ResetButton {
        field: row.title
        hint: Tr.t("common.asInFile")
        enabled: row.current !== row.original
        onClicked: row.edited(row.original)
    }
}
