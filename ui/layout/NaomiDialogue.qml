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
    required property rect figure
    readonly property bool menu: chat.view === "menu"
    readonly property int margin: Math.max(10, Tokens.gap + 4)
    readonly property bool left: figure.x + figure.width / 2 >= width / 2
    readonly property real side: left ? figure.x : width - figure.x - figure.width
    readonly property bool narrow: side < 248 + 2 * margin
    // On a portrait output use the larger space above or below the face.
    // The entire excluded height is a conservative upper bound on the top inset.
    readonly property real upper: figure.y - Math.max(0, (display?.height ?? height) - height)
    readonly property real lower: figure.y + figure.height * 0.24
    readonly property bool below: narrow && height - lower > upper
    readonly property real space: Math.max(0, (narrow ? width : side) - 2 * margin)
    readonly property real start: below ? Math.max(0, lower) : 0
    readonly property real room: Math.max(0, (narrow && !below ? Math.min(upper, height) : height) - start - 2 * margin)
    function horizontal(w: real): real {
        return Math.round(narrow ? (width - w) / 2 : left ? figure.x - margin - w : figure.x + figure.width + margin);
    }
    function vertical(h: real): real {
        const target = narrow ? start + room + margin : figure.y + figure.height - Math.max(Tokens.islandHeight, Tokens.panelHeight);
        return Math.round(Math.max(start + margin, Math.min(start + room + margin, target) - h));
    }
    screen: display
    readonly property bool passive: !chat.view && !!chat.aside.text
    visible: (chat.floating || passive) && !!display && !chat.quickBlocked
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    // Ask the compositor for its actual usable area, including external docks.
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "hoshira-naomi-dialogue"
    WlrLayershell.keyboardFocus: visible && !passive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: passive ? invitationHit : null
    readonly property Region invitationHit: Region {
        x: invitation.x; y: invitation.y; width: invitation.width; height: invitation.height; radius: Tokens.radius
    }
    Shortcut { sequence: "Escape"; enabled: panel.visible && !panel.passive; onActivated: panel.chat.close() }
    MouseArea {
        anchors.fill: parent
        enabled: !panel.passive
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
        x: Math.max(panel.margin, Math.min(panel.width - width - panel.margin,
            panel.figure.x + panel.figure.width / 2 - (panel.left ? width - 28 : 28)))
        y: Math.max(panel.margin, panel.upper - height - 10)
        Rectangle {
            x: panel.left ? parent.width - 34 : 22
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
        visible: panel.menu
        chat: panel.chat
        width: Math.min(panel.width - 2 * panel.margin, implicitWidth)
        height: Math.min(panel.height - 2 * panel.margin, implicitHeight)
        x: panel.space >= width && panel.menu ? panel.horizontal(width) : Math.max(panel.margin, Math.min(panel.width - width - panel.margin,
            panel.figure.x + panel.figure.width / 2 - width / 2))
        y: Math.max(panel.margin, Math.min(panel.height - height - panel.margin,
            panel.upper + panel.figure.height * .16 - height / 2))
    }
    QuickChat {
        id: quick
        objectName: "naomi-quick"
        chat: panel.chat
        visible: panel.chat.view === "quick"
        width: Math.min(panel.space, 440 + 6 * Tokens.delta)
        available: panel.room
        x: panel.horizontal(width)
        y: panel.vertical(height)
        onVisibleChanged: if (visible) Qt.callLater(focusEditor)
    }
}
