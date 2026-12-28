pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

Rectangle {
    id: group
    required property string heading
    required property string icon
    property string description: ""
    default property alias fields: controls.data
    readonly property int inset: Math.max(16, Tokens.gap + 10)
    Layout.fillWidth: true
    implicitHeight: contents.implicitHeight + 2 * inset
    radius: Tokens.radius + 4
    color: Tokens.light ? Qt.tint(Tokens.panel, Qt.alpha("white", 0.68)) : Qt.alpha(Tokens.text, 0.052)
    border.width: Tokens.light ? 1 : 0
    border.color: Qt.alpha(Tokens.text, 0.12)

    ColumnLayout {
        id: contents
        x: group.inset
        y: group.inset
        width: Math.max(0, group.width - 2 * group.inset)
        spacing: 10
        RowLayout {
            visible: !!group.heading
            spacing: 10
            Glyph { kind: group.icon; ink: Tokens.accent }
            PageText {
                Layout.fillWidth: true
                heading: true
                text: group.heading
                wrapMode: Text.Wrap
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !!text
            text: group.description
            wrapMode: Text.Wrap
        }
        ColumnLayout {
            id: controls
            Layout.fillWidth: true
            spacing: Math.max(6, Tokens.gap)
        }
    }
}
