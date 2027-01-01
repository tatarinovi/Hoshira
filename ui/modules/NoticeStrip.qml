pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Templates as T
import "../design"
import "../services"

Item {
    id: root
    required property Notices service
    required property string outputName
    implicitWidth: bell.width
    T.AbstractButton {
        id: bell
        anchors.centerIn: parent
        width: Tokens.itemHeight + Tokens.gap
        height: Tokens.itemHeight
        hoverEnabled: true
        Accessible.name: Tr.t("common.notifications")
        onClicked: root.service.openCenter(root.outputName)
        HoverHandler { enabled: Tokens.expressive; cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            border.width: Tokens.expressive && bell.visualFocus ? 2 : 0
            border.color: Tokens.focusRing
            radius: Tokens.corner(height / 2)
            color: Tokens.expressive && bell.down ? Tokens.primaryContainer : bell.hovered || bell.visualFocus ? Tokens.hover : "transparent"
        }
        contentItem: Item {
            Glyph {
                anchors.centerIn: parent
                kind: "bell"
                muted: false
            }
        }
        Rectangle {
            visible: root.service.link.unread
            anchors.right: parent.right
            width: Math.max(16, count.implicitWidth + 6)
            height: 16
            radius: 8
            color: Tokens.badge
            Text {
                id: count
                anchors.centerIn: parent
                text: root.service.link.unreadCount
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.caption
                color: Tokens.accentInk
            }
        }
    }
}
