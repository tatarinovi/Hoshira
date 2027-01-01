pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: row
    required property string title
    required property var options
    required property var current
    property var initial: options[0][0]
    signal chosen(var value)
    Layout.fillWidth: true
    spacing: 8
    RowLayout {
        PageText { Layout.fillWidth: true; color: Tokens.text; font.pixelSize: Tokens.body; text: row.title; wrapMode: Text.Wrap }
        ResetButton {
            field: row.title
            enabled: row.current !== row.initial
            hint: row.options.find(o => o[0] === row.initial)?.[1] ?? Tr.t("common.defaultValue")
            onClicked: row.chosen(row.initial)
        }
    }
    Flow {
        Accessible.role: Accessible.Grouping
        Accessible.name: row.title
        Layout.fillWidth: true
        spacing: Tokens.expressive ? 5 : 8
        Repeater {
            model: row.options
            ActionButton {
                required property var modelData
                text: modelData[1]
                implicitHeight: Tokens.itemHeight + (Tokens.expressive ? 8 : 4)
                // Keep the same reservation when selection moves between rows.
                leftPadding: Tokens.expressive ? 30 : 9
                rightPadding: Tokens.expressive ? 14 : 9
                leadingGlyph: Tokens.expressive && selected ? "check" : ""
                Accessible.role: Accessible.RadioButton
                selected: row.current === modelData[0]
                onClicked: row.chosen(modelData[0])
            }
        }
    }
}
