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
    required property real minimum
    required property real maximum
    property real step: 1
    property string suffix: ""
    signal edited(real number)
    Layout.fillWidth: true
    spacing: 12
    PageText {
        Layout.preferredWidth: 216
        Layout.minimumWidth: 116
        text: row.title
        color: Tokens.text
        font.pixelSize: Tokens.body
        wrapMode: Text.Wrap
    }
    LevelSlider {
        id: slider
        Accessible.name: row.title
        Layout.fillWidth: true
        Layout.minimumWidth: 72
        from: row.minimum
        to: row.maximum
        stepSize: row.step
        snapMode: LevelSlider.SnapAlways
        value: row.current
        onMoved: if (!pressed) row.edited(value)
        onPressedChanged: if (!pressed && value !== row.current) row.edited(value)
    }
    PageText {
        Layout.preferredWidth: 80 + Math.max(0, Tokens.delta) * 4
        horizontalAlignment: Text.AlignRight
        font.family: Tokens.numberFont
        font.pixelSize: Tokens.body
        color: Tokens.text
        text: Number(slider.value.toFixed(2)).toLocaleString(Qt.locale(Tr.localeName), "f", row.step < 0.1 ? 2 : row.step < 1 ? 1 : 0) + row.suffix
    }
    ResetButton {
        field: row.title
        hint: row.resetHint
        enabled: row.current !== row.resetValue
        onClicked: row.edited(row.resetValue)
    }
}
