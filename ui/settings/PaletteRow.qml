pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../design"

RowLayout {
    id: paletteRow
    required property string title
    required property string current
    required property var colors
    property string resetColor: colors[0]
    property bool isDefault: current === resetColor
    signal chosen(string hex)
    Accessible.role: Accessible.Grouping
    Accessible.name: paletteRow.title
    spacing: 8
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
            Accessible.role: Accessible.RadioButton
            Accessible.checkable: true
            Accessible.checked: swatch.modelData === paletteRow.current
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
        objectName: "hex-" + paletteRow.objectName
        FontMetrics { id: metrics; font: custom.font }
        Layout.minimumWidth: Math.ceil(Math.max(metrics.advanceWidth("#000000"), contentWidth)) + leftPadding + rightPadding + 2
        Layout.preferredWidth: Math.max(104, Layout.minimumWidth)
        font.family: Tokens.monoFont
        Accessible.name: paletteRow.title + Tr.t("paletteRow.hex")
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
        hint: paletteRow.resetColor ? Tr.t("common.default") + paletteRow.resetColor : Tr.t("paletteRow.systemAccent")
        enabled: !paletteRow.isDefault || custom.text !== paletteRow.current
        onClicked: {
            custom.text = Qt.binding(() => paletteRow.current);
            paletteRow.chosen(paletteRow.resetColor);
        }
    }
}
