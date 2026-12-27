// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Sorae on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import QtQuick.Controls

AbstractButton {
    id: root
    HoverHandler { enabled: root.enabled; cursorShape: Qt.PointingHandCursor }
    implicitWidth: Math.max(36, contentItem.implicitWidth + 20)
    implicitHeight: 36
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    background: Rectangle {
        radius: Tokens.gap
        color: root.down ? Tokens.surface : root.hovered ? Tokens.hover : Qt.alpha(Tokens.panel, 0.28)
        Behavior on color { ColorAnimation { duration: Tokens.fade } }
        border.width: root.visualFocus ? 2 : 0
        border.color: Tokens.accent
        opacity: root.enabled ? 1 : 0.35
    }
    contentItem: IslandLabel {

        text: root.text
        font.pixelSize: 12
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        opacity: root.enabled ? 1 : 0.35
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
    }
}
