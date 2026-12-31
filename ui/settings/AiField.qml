pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

RowLayout {
    id: row
    required property string title
    required property string current
    property string hint: ""
    property bool numeric: false
    readonly property bool dirty: input.text.trim() !== current
    signal edited(string value)
    Layout.fillWidth: true
    spacing: Tokens.gap
    PageText { text: row.title; color: Tokens.text; Layout.preferredWidth: 134; wrapMode: Text.Wrap }
    Field {
        id: input
        Accessible.name: row.title
        Layout.fillWidth: true
        Layout.minimumWidth: 60
        placeholderText: row.hint
        text: row.current
        onAccepted: if (row.dirty && (!row.numeric || /^\d+$/.test(text))) row.edited(text.trim())
        Keys.onEscapePressed: text = Qt.binding(() => row.current)
    }
    ActionButton {
        leadingGlyph: "check"
        text: Tr.t("common.apply")
        enabled: row.dirty && (!row.numeric || /^\d+$/.test(input.text))
        onClicked: row.edited(input.text.trim())
    }
}
