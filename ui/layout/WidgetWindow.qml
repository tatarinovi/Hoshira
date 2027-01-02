pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"
import "../modules/desktop"
import "../modules/desktop/Board.js" as Board

// Niri excludes surfaces placed within the backdrop from pointer hit testing.
// This surface contains no artwork. Both windows cover the same logical output.
GlassWindow {
    id: desktop
    required property WidgetBoard board
    required property DesktopTools tools
    required property var display
    readonly property string outputName: display?.name ?? ""
    screen: display
    anchors { left:true;right:true;top:true;bottom:true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    normalNamespace: "hoshira-widgets"
    property bool showBoard: true
    lensEnabled: Tokens.liquidGlass && !!board?.items.some(w => Board.liquidPlate(w))
    liquidRegion: WidgetGlassRegion { board: desktop.board }
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    requestedVisible: !!display && showBoard && !!board

    function cardAt(x: real, y: real): var {
        const card = board.cardAt(x - board.x, y - board.y);
        return card instanceof WidgetFace ? card : null;
    }
    function controlAt(x: real, y: real): var {
        let item = cardAt(x,y);
        const point = Qt.point(x - board.x, y - board.y);
        while (item && item.enabled) {
            if (item instanceof ActionButton || item instanceof Flickable)
                return item;
            const local = item.mapFromItem(board, point);
            item = item.childAt(local.x, local.y);
        }
        return null;
    }
    function scroll(note: Flickable, offset: real): void {
        const span = Math.max(0, note.contentHeight - note.height);
        note.contentY = note.originY + Math.max(0, Math.min(span, offset - note.originY));
    }
    MouseArea {
        anchors.fill: parent
        z: 1
        // Route input once even when the board moves to this surface. Forward only
        // scene changes, without binding every card to pointer coordinates.
        hoverEnabled: desktop.board?.items.some(w => (w.kind === "scene" || (w.kind === "music" && (w.cover || w.face === "poster" || w.face === "strip"))) && !w.hidden) ?? false
        onExited: if (desktop.board) desktop.board.hoveredScene = -1
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property var target: null
        property real origin: 0
        onPressed: event => {
            target = null;
            if (event.button !== Qt.LeftButton) return;
            target = desktop.controlAt(event.x, event.y);
            if (!target) event.accepted = false;
            else if (target instanceof Flickable) origin = target.contentY + event.y;
        }
        onPositionChanged: event => {
            if (hoverEnabled) {
                const card = desktop.cardAt(event.x,event.y);
                desktop.board.hoveredScene = ["scene","music"].includes(card?.kind) ? card.index : -1;
            }
            if (pressed && target instanceof Flickable)
                desktop.scroll(target, origin - event.y);
        }
        onReleased: event => {
            if (target instanceof ActionButton && target === desktop.controlAt(event.x, event.y))
                target.click();
            target = null;
        }
        onCanceled: target = null
        onClicked: event => {
            if (event.button === Qt.RightButton) {
                const card = desktop.cardAt(event.x,event.y);
                desktop.tools.contextMenu(desktop.outputName,Qt.point(event.x,event.y),card?.index ?? -1);
            }
        }
        onWheel: event => {
            const note = desktop.controlAt(event.x,event.y);
            event.accepted = note instanceof Flickable;
            if (event.accepted)
                desktop.scroll(note, note.contentY - (event.pixelDelta.y || event.angleDelta.y * 0.4));
        }
    }
}
