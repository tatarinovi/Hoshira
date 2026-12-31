pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

RowLayout {
    id: row
    required property string title
    required property real current
    required property real resetValue
    property string resetHint: Tr.t("common.default") + resetValue + suffix
    property real minimum: 0
    property real maximum: 1000
    property real step: 1
    property int decimals: 0
    property string suffix: Tr.t("common.millisecondsSuffix")
    signal edited(real number)
    Layout.fillWidth: true
    spacing: 8
    PageText {
        Layout.preferredWidth: 204
        Layout.minimumWidth: 100
        text: row.title
        color: Tokens.text
        font.pixelSize: Tokens.body
        wrapMode: Text.Wrap
    }
    LevelSlider {
        id: slider
        Accessible.name: row.title
        Layout.fillWidth: true
        Layout.minimumWidth: 48
        from: row.minimum
        to: row.maximum
        stepSize: row.step
        snapMode: LevelSlider.SnapAlways
        value: row.current
        onMoved: if (!pressed) row.edited(Number(value.toFixed(row.decimals)))
        onPressedChanged: if (!pressed && value !== row.current) row.edited(Number(value.toFixed(row.decimals)))
    }
    Field {
        id: entry
        objectName: row.objectName + "-input"
        Accessible.name: row.title + row.suffix
        Layout.preferredWidth: row.decimals > 2 ? 110 : 75
        font.family: Tokens.numberFont
        horizontalAlignment: TextInput.AlignRight
        text: String(row.current)
        selectByMouse: true
        color: acceptableInput ? Tokens.text : Tokens.warning
        validator: DoubleValidator {
            bottom: row.minimum
            top: row.maximum
            decimals: row.decimals
            locale: "C"
            notation: DoubleValidator.StandardNotation
        }
        function submit(): void {
            const number = Number(text);
            if (acceptableInput && Number.isFinite(number) && number !== row.current)
                row.edited(number);
            text = Qt.binding(() => String(row.current));
        }
        onEditingFinished: submit()
        onActiveFocusChanged: if (!activeFocus && !acceptableInput) text = Qt.binding(() => String(row.current))
        Keys.onEscapePressed: text = Qt.binding(() => String(row.current))
    }
    PageText { visible: !!text; text: row.suffix }
    ResetButton {
        field: row.title
        hint: row.resetHint
        enabled: row.current !== row.resetValue
        onClicked: row.edited(row.resetValue)
    }
}
