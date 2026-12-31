pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

RowLayout {
    id: row
    required property string title
    required property string current
    required property string original
    property string hint: ""
    property bool colorPreview: false
    signal edited(string value)
    Layout.fillWidth: true
    spacing: 10
    PageText {
        Layout.preferredWidth: 160
        Layout.minimumWidth: 108
        text: row.title
        color: Tokens.text
        font.pixelSize: Tokens.body
        wrapMode: Text.Wrap
    }
    Rectangle {
        visible: row.colorPreview
        implicitWidth: 23
        implicitHeight: 23
        radius: 12
        color: /^#[0-9a-f]{6}/i.test(row.current) ? row.current.slice(0,7) : "transparent"
        border.color: Tokens.divider
    }
    Field {
        id: field
        Layout.fillWidth: true
        text: row.current
        placeholderText: row.hint
        Accessible.name: row.title
        maximumLength: row.colorPreview ? 9 : 4096
        onTextEdited: row.edited(text)
    }
    ResetButton {
        field: row.title
        hint: Tr.t("common.asInFile")
        enabled: row.current !== row.original
        onClicked: row.edited(row.original)
    }
}
