pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

RowLayout {
    id: row
    required property int index
    required property var modelData
    required property var entries
    required property string title
    property string detail: ""
    property bool readOnly: false
    property bool confirming: false
    signal edit()
    signal changed(var values)
    Layout.fillWidth: true
    spacing: 8

    function move(offset: int): void {
        const next = entries.slice();
        const item = next.splice(index, 1)[0];
        if (offset) next.splice(index + offset, 0, item);
        changed(next);
    }

    PageText {
        text: String(row.index + 1)
        font.family: Tokens.numberFont
        Layout.minimumWidth: 24
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: 2
        PageText {
            Layout.fillWidth: true
            text: row.title
            color: Tokens.text
            font.pixelSize: Tokens.body
            wrapMode: Text.Wrap
        }
        PageText {
            Layout.fillWidth: true
            font.pixelSize: Tokens.caption
            text: row.detail
            visible: !!text
            wrapMode: Text.Wrap
        }
    }
    component Tool: ActionButton {
        id: tool
        required property string glyph
        visible: !row.readOnly && !row.confirming
        implicitWidth: 36
        implicitHeight: 36
        Accessible.name: text + " · " + row.title
        contentItem: Glyph { kind: tool.glyph; size: 16 }
        Hint { showing: tool.hovered || tool.visualFocus; text: tool.text }
    }
    Tool { glyph: "up"; text: "Выше"; enabled: row.index > 0; onClicked: row.move(-1) }
    Tool { glyph: "down"; text: "Ниже"; enabled: row.index < row.entries.length - 1; onClicked: row.move(1) }
    Tool { glyph: "edit"; text: "Изменить"; onClicked: row.edit() }
    Tool { glyph: "trash"; text: "Удалить"; onClicked: row.confirming = true }
    ActionButton { visible: row.confirming; text: "Отмена"; onClicked: row.confirming = false }
    ActionButton { visible: row.confirming; text: "Удалить"; selected: true; onClicked: row.move(0) }
}
