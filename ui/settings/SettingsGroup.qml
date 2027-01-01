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
    color: Tokens.expressive ? Tokens.surfaceHigh : Tokens.light ? Qt.tint(Tokens.panel, Qt.alpha("white", 0.68)) : Qt.alpha(Tokens.text, 0.052)
    border.width: Tokens.light && !Tokens.expressive ? 1 : 0
    border.color: Qt.alpha(Tokens.text, 0.10)

    ColumnLayout {
        id: contents
        x: group.inset
        y: group.inset
        width: Math.max(0, group.width - 2 * group.inset)
        spacing: 12
        RowLayout {
            visible: !!group.heading
            spacing: Tokens.expressive ? 12 : 8
            Rectangle {
                implicitWidth: Tokens.expressive ? 36 : 18
                implicitHeight: implicitWidth
                radius: Tokens.corner(14)
                color: Tokens.expressive ? Tokens.secondaryContainer : "transparent"
                Glyph {
                    anchors.centerIn: parent
                    kind: group.icon
                    size: Tokens.expressive ? 20 : 18
                    ink: Tokens.expressive ? Tokens.secondaryContainerInk : Tokens.muted
                }
            }
            PageText {
                Layout.fillWidth: true
                heading: true
                font.pixelSize: Tokens.expressive ? Tokens.subtitle + 2 : Tokens.subtitle
                text: group.heading
                wrapMode: Text.Wrap
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !!text
            text: group.description
            color: Tokens.expressive ? Tokens.muted : Qt.alpha(Tokens.text, 0.78)
            wrapMode: Text.Wrap
        }
        ColumnLayout {
            id: controls
            Layout.fillWidth: true
            spacing: Math.max(6, Tokens.gap)
        }
    }
}
