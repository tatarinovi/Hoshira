// SPDX-License-Identifier: GPL-3.0-only
// Based on iNiR by snowarch (https://github.com/snowarch/inir).
// Modified for Hoshira on 2027-01-01. See LICENSES/Material.md.
pragma ComponentBehavior: Bound
import QtQuick
import "../design"

// Only the visual delegate. The host retains keyboard, pointer and accessibility
// handling and supplies the confirmed state of its existing service.
Item {
    id: root
    required property string buttonIcon
    required property string name
    required property string statusText
    required property bool selected
    required property bool hovered
    required property bool pressed
    readonly property bool wide: width >= 104
    readonly property color ink: selected ? Tokens.accentInk : Tokens.text

    Glyph {
        id: mark
        x: root.wide ? 6 : Math.round((parent.width - width) / 2)
        anchors.verticalCenter: parent.verticalCenter
        size: 23
        scale: root.pressed ? .84 : root.hovered ? 1.08 : 1
        Behavior on scale {
            enabled: !Tokens.reducedMotion
            SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.005 }
        }
        ink: root.ink
        kind: root.buttonIcon
    }
    Column {
        visible: root.wide
        anchors.left: mark.right
        anchors.leftMargin: 9
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        Text {
            id: title
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.name
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.body
            font.weight: Font.DemiBold
            color: root.ink
        }
        Text {
            id: detail
            width: parent.width
            visible: text.length > 0
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.statusText
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.caption
            color: root.ink
            opacity: 0.88
        }
    }
    Hint {
        showing: root.hovered && (!root.wide || title.truncated || detail.truncated)
        text: root.name + (root.statusText ? " · " + root.statusText : "")
    }
}
