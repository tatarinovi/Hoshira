pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../design"

RowLayout {
    id: paletteRow
    required property string title
    required property string current
    required property var colors
    signal chosen(string hex)
    spacing: 7
    Layout.fillWidth: true
    PageText {
        text: paletteRow.title
        wrapMode: Text.Wrap
        Layout.fillWidth: true
        font.pixelSize: Tokens.body
        color: Tokens.text
    }
    Repeater {
        model: paletteRow.colors
        T.AbstractButton {
            id: swatch
            required property string modelData
            implicitWidth: 32
            implicitHeight: 32
            Accessible.name: paletteRow.title + " " + modelData
            focusPolicy: Qt.StrongFocus
            hoverEnabled: true
            onClicked: paletteRow.chosen(modelData)
            background: Rectangle {
                radius: 16
                color: "transparent"
                border.width: swatch.modelData === paletteRow.current ? 2 : 1
                border.color: swatch.visualFocus || swatch.hovered || swatch.modelData === paletteRow.current ? Tokens.text : Tokens.divider
                Rectangle { anchors.fill: parent; anchors.margins: 4; radius: 13; color: swatch.modelData }
            }
        }
    }
    Field {
        id: custom
        Layout.preferredWidth: 104
        Accessible.name: paletteRow.title + " в формате HEX"
        text: paletteRow.current
        maximumLength: 7
        validator: RegularExpressionValidator { regularExpression: /#[a-fA-F0-9]{6}/ }
        color: acceptableInput ? Tokens.text : Tokens.warning
        onEditingFinished: {
            if (acceptableInput && text.toLowerCase() !== paletteRow.current)
                paletteRow.chosen(text.toLowerCase());
            text = Qt.binding(() => paletteRow.current);
        }
    }
    ResetButton {
        field: paletteRow.title
        hint: "По умолчанию · " + paletteRow.colors[0]
        enabled: paletteRow.current !== paletteRow.colors[0] || custom.text !== paletteRow.colors[0]
        onClicked: {
            custom.text = Qt.binding(() => paletteRow.current);
            paletteRow.chosen(paletteRow.colors[0]);
        }
    }
}
