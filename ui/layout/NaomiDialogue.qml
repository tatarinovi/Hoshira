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
