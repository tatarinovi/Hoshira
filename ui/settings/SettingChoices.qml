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
    signal activated(var value, Item control)
    onActivated: value => chosen(value)
    Layout.fillWidth: true
    spacing: 8
    RowLayout {
        PageText { Layout.fillWidth: true; color: Tokens.text; font.pixelSize: Tokens.body; text: row.title; wrapMode: Text.Wrap }
        ResetButton {
            field: row.title
            enabled: row.current !== row.initial
            hint: row.options.find(o => o[0] === row.initial)?.[1] ?? Tr.t("common.defaultValue")
            onClicked: row.activated(row.initial, this)
        }
    }
    Flow {
        Accessible.role: Accessible.Grouping
        Accessible.name: row.title
        Layout.fillWidth: true
        spacing: Tokens.expressive ? 2 : 8
        // Flow may wrap the group on resize or when the label language changes.
        onPositioningComplete: {
            if (!Tokens.expressive) return;
            for (let i = 0; i < choices.count; ++i) {
                const button = choices.itemAt(i) as ActionButton;
                if (!button) continue;
                const joinsPrevious = choices.itemAt(i - 1)?.y === button.y;
                const joinsNext = choices.itemAt(i + 1)?.y === button.y;
                button.joinLeft = effectiveLayoutDirection === Qt.LeftToRight ? joinsPrevious : joinsNext;
                button.joinRight = effectiveLayoutDirection === Qt.LeftToRight ? joinsNext : joinsPrevious;
            }
        }
        Repeater {
            id: choices
            model: row.options
            ActionButton {
                required property var modelData
                text: modelData[1]
                connected: Tokens.expressive
                leftPadding: Tokens.expressive ? (selected ? 30 : 14) : 9
                rightPadding: Tokens.expressive ? 14 : 9
                leadingGlyph: Tokens.expressive && selected ? "check" : ""
                Accessible.role: Accessible.RadioButton
                selected: row.current === modelData[0]
                onClicked: row.activated(modelData[0], this)
            }
        }
    }
}
