pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

Rectangle {
    id: group
    required property string heading
    required property string icon
    property string description: ""
    Accessible.role: Accessible.Grouping
    Accessible.name: group.heading
    Accessible.description: group.description
    default property alias fields: controls.data
    readonly property int inset: Math.max(16, Tokens.gap + 8)
    Layout.fillWidth: true
    implicitHeight: contents.implicitHeight + 2 * inset
    radius: Tokens.corner(Tokens.expressive ? 24 : 16)
    color: Tokens.expressive ? Tokens.container : Tokens.light ? Qt.tint(Tokens.panel, Qt.alpha("white", 0.68)) : Qt.alpha(Tokens.text, 0.052)
    border.width: Tokens.light ? 1 : 0
    border.color: Qt.alpha(Tokens.text, 0.10)

    ColumnLayout {
        id: contents
        x: group.inset
        y: group.inset
        width: Math.max(0, group.width - 2 * group.inset)
        spacing: 12
        RowLayout {
            visible: !!group.heading
            spacing: 8
            Glyph { kind: group.icon; size: 18; ink: Tokens.muted }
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
            color: Qt.alpha(Tokens.text, 0.78)
            wrapMode: Text.Wrap
        }
        ColumnLayout {
            id: controls
            Layout.fillWidth: true
            spacing: Math.max(6, Tokens.gap)
        }
    }
}
