pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"
import "../modules/naomi"
import "../services"

PanelWindow { // qmllint disable uncreatable-type
    id: panel
    required property NaomiChat chat
    required property var display
    required property rect headBounds
    readonly property bool menu: chat.view === "menu"
    readonly property int margin: Math.max(10, Tokens.gap + 4)
    readonly property bool left: headBounds.x + headBounds.width / 2 >= width / 2
    readonly property real side: left ? headBounds.x : width - headBounds.x - headBounds.width
    // Обе поверхности в координатах выхода. Запас под панели нужен
    // у верхней границы, но не между макушкой и облачком.
    readonly property int topLimit: margin + Math.max(Tokens.islandHeight, Tokens.panelHeight)
    readonly property real head: headBounds.x + headBounds.width / 2
    readonly property int ceiling: Math.round(Math.min(height - margin, headBounds.y - 8))
    function above(w: real): int {
        return Math.round(Math.max(margin, Math.min(width - margin - w, head - w / 2)));
    }
    component Rise: NumberAnimation {
        required property Item box
        target: box
        property: "reveal"
        from: 0; to: 1
        duration: Tokens.revealMotion
        easing.type: Easing.OutCubic
        running: box.visible
    }
    screen: display
    readonly property bool passive: !chat.view && !!chat.aside.text
    // При закрытии оставляем только изображение до конца затухания.
    readonly property bool closing: !chat.view && !passive && chat.onDesktop && actions.reveal > 0
    visible: (chat.floating || passive || closing) && !!display && !chat.quickBlocked
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "hoshira-naomi-dialogue"
    WlrLayershell.keyboardFocus: visible && chat.floating ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: closing ? emptyHit : passive ? invitationHit : null
    readonly property Region emptyHit: Region {}
    readonly property Region invitationHit: Region {
        x: invitation.x; y: invitation.y; width: invitation.width; height: invitation.height; radius: Tokens.radius
    }
    Shortcut { sequence: "Escape"; enabled: panel.visible && panel.chat.floating; onActivated: panel.chat.close() }
    MouseArea {
        anchors.fill: parent
        enabled: panel.chat.floating
        acceptedButtons: Qt.AllButtons
        onPressed: event => {
            const box = panel.menu ? actions : quick;
            if (!box.contains(box.mapFromItem(parent, event.x, event.y))) panel.chat.close();
        }
    }
    // На других выходах точка нажатия не попадает в эту Wayland-поверхность.
    Variants {
        model: panel.visible && panel.chat.floating ? Quickshell.screens.filter(s => s !== panel.display) : []
        PanelWindow { // qmllint disable uncreatable-type
            required property var modelData
            screen: modelData
            color: "transparent"
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "hoshira-naomi-dismiss"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: panel.chat.close()
            }
        }
    }
    PopupSurface {
        id: invitation
        objectName: "naomi-invitation"
        visible: panel.passive
        width: Math.min(panel.width - 2 * panel.margin, 330, label.implicitWidth + 32)
        height: label.implicitHeight + 22
        x: panel.above(width)
        y: Math.max(panel.margin, panel.ceiling - height)
        property real reveal: 1
        Rise { box: invitation }
        opacity: reveal
        transform: Translate { y: (1 - invitation.reveal) * 10 }
        Rectangle {
            x: Math.max(18, Math.min(parent.width - 30, panel.head - invitation.x - 6))
            y: parent.height - 7
            width: 12; height: 12
            rotation: 45
            color: invitation.color
        }
        Text {
            id: label
            anchors.centerIn: parent
            width: parent.width - 32
            text: panel.chat.aside.text
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.body
            color: Tokens.text
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: panel.chat.acceptAside()
        }
    }
    RadialMenu {
        id: actions
        objectName: "naomi-menu"
        visible: panel.menu || panel.closing
        chat: panel.chat
        width: Math.min(panel.width - 2 * panel.margin, implicitWidth)
        height: Math.min(panel.height - 2 * panel.margin, implicitHeight)
        x: panel.side >= width + 2 * panel.margin
            ? (panel.left ? panel.headBounds.x - 6 - width : panel.headBounds.x + panel.headBounds.width + 6)
            : panel.above(width)
        y: Math.round(Math.max(panel.margin, Math.min(panel.height - height - panel.margin,
            panel.side >= width + 2 * panel.margin ? panel.headBounds.y + panel.headBounds.height / 2 - height / 2
                : panel.ceiling - height)))
    }
    QuickChat {
        id: quick
        objectName: "naomi-quick"
        chat: panel.chat
        visible: panel.chat.view === "quick"
        width: Math.min(panel.width - 2 * panel.margin, 440 + 6 * Tokens.delta)
        available: Math.max(0, panel.ceiling - panel.topLimit)
        x: panel.above(width)
        y: Math.max(panel.margin, panel.ceiling - height)
        property real reveal: 1
        Rise { box: quick }
        opacity: reveal
        transform: Translate { y: (1 - quick.reveal) * 10 }
        onVisibleChanged: if (visible) Qt.callLater(focusEditor)
    }
}
