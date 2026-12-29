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
    readonly property bool above: side < 248 + 2 * margin
    readonly property real space: Math.max(0, (above ? width : side) - 2 * margin)
    readonly property real room: Math.max(0, height - 2 * margin - (above ? figure.height : 0))
    function horizontal(w: real): real {
        return Math.round(above ? (width - w) / 2 : left ? figure.x - margin - w : figure.x + figure.width + margin);
    }
    function vertical(h: real): real {
        const target = above ? room + margin : figure.y + figure.height - Math.max(Tokens.islandHeight, Tokens.panelHeight);
        return Math.round(Math.max(margin, Math.min(room + margin, target) - h));
    }
    screen: display
    visible: chat.floating && !!display && !chat.quickBlocked
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    // Ask the compositor for its actual usable area, including external docks.
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "hoshira-naomi-dialogue"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: menu ? menuHit : quick.hits
    readonly property Region menuHit: Region {
        x: actions.x; y: actions.y; width: actions.width; height: actions.height; radius: Tokens.radius
    }
    Shortcut { sequence: "Escape"; enabled: panel.visible; onActivated: panel.chat.close() }
    NaomiMenu {
        id: actions
        objectName: "naomi-menu"
        visible: panel.menu
        chat: panel.chat
        width: Math.min(panel.space, implicitWidth)
        x: panel.horizontal(width)
        y: panel.vertical(height)
    }
    QuickChat {
        id: quick
        objectName: "naomi-quick"
        chat: panel.chat
        onLeft: panel.left
        visible: panel.chat.view === "quick"
        width: Math.min(panel.space, 372 + 6 * Tokens.delta)
        available: panel.room
        x: panel.horizontal(width)
        y: panel.vertical(height)
        onVisibleChanged: if (visible) Qt.callLater(focusEditor)
    }
}
