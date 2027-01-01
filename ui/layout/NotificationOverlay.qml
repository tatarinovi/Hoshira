pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"
import "../modules"
import "../services"
import "BannerPlacement.js" as Placement

PanelWindow { // qmllint disable uncreatable-type
    id: overlay
    required property Notices notices
    required property string activeOutput
    required property string primaryOutput
    property string pinned: ""
    readonly property bool line: notices.link.panelMode === "line"
    readonly property var panelMap: line ? notices.link.lineLayouts : notices.link.layouts
    readonly property var destination: Placement.choose(Quickshell.screens.map(s => s.name), panelMap,
        pinned, activeOutput, primaryOutput)
    readonly property string zone: destination.zone
    readonly property bool atTop: zone.startsWith("top_")
    readonly property var layout: panelMap[destination.output] ?? panelMap["*"] ?? ({})
    readonly property bool islandEdge: Object.keys(layout).some(key =>
        key.startsWith(atTop ? "top_" : "bottom_") && layout[key].includes("island"))
    readonly property int inset: line && atTop ? Tokens.lineHeight + Tokens.gap : notices.link.panelStyle === "capsules" ? Tokens.islandHeight + 2 * Tokens.gap
        : (islandEdge ? Tokens.islandHeight + 2 * Tokens.gap : Tokens.panelHeight) + Tokens.gap

    readonly property var display: Quickshell.screens.find(s => s.name === destination.output) ?? null
    screen: display
    visible: false
    // A layer-surface map can synchronously initialize child bindings.
    function updateSurface(): void {
        const shown = !notices.concealed && !!destination.output && stack.painted;
        pinned = shown ? destination.output : "";
        visible = shown;
    }
    Connections {
        target: overlay.notices
        function onConcealedChanged() { overlay.updateSurface(); }
    }
    onDestinationChanged: Qt.callLater(updateSurface)
    anchors {
        top: overlay.atTop
        bottom: !overlay.atTop
        left: overlay.zone.endsWith("_left")
        right: overlay.zone.endsWith("_right")
    }
    // Margins is exported as a value type in Quickshell 0.3.2. qmllint loses its members.
    // qmllint disable missing-property
    margins.top: atTop ? inset : 0
    margins.bottom: atTop ? 0 : inset
    margins.left: Tokens.gap
    margins.right: Tokens.gap
    // qmllint enable missing-property
    readonly property int cardWidth: Math.min(364 + Math.max(0, Tokens.delta) * 14, (display?.width ?? 400) - 2 * Tokens.gap)
    // Provide room for inward swipes without resizing the Wayland surface mid-gesture.
    implicitWidth: Math.min(cardWidth * (anchors.left || anchors.right ? 2 : 3),
                            (display?.width ?? 400) - 2 * Tokens.gap)
    implicitHeight: Math.min(stack.maximumHeight, (display?.height ?? 640) - inset - Tokens.gap)
    exclusionMode: ExclusionMode.Ignore
    readonly property bool nativeLens: Tokens.liquidGlass
    property string bannerNamespace: "hoshira-notifications"
    WlrLayershell.namespace: bannerNamespace
    onNativeLensChanged: {
        const shown = visible;
        visible = false;
        bannerNamespace = nativeLens ? "hoshira-liquid-notifications" : "hoshira-notifications";
        if (shown) Qt.callLater(updateSurface);
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    // Only the three visible, animated card bounds receive pointer events or blur.
    component CardRegion: Region {
        required property NotificationCard card
        property bool blur: false
        x: Math.round(stack.x + card.x)
        y: Math.round(card.y)
        width: (blur ? card.blurVisible : card.opacity > 0.02) ? Math.round(card.width) : 0
        height: Math.round(card.height)
        radius: stack.corner
    }
    mask: Region {
        CardRegion { card: stack.tiles[0] }
        CardRegion { card: stack.tiles[1] }
        CardRegion { card: stack.tiles[2] }
    }
    BackgroundEffect.blurRegion: Tokens.expressive ? null : overlay.bannerBlur
    readonly property Region bannerBlur: Region {
        CardRegion { card: stack.tiles[0]; blur: true }
        CardRegion { card: stack.tiles[1]; blur: true }
        CardRegion { card: stack.tiles[2]; blur: true }
    }
    NotificationStack {
        id: stack
        width: overlay.cardWidth
        height: parent.height
        x: overlay.anchors.left ? 0 : (parent.width - width) / (overlay.anchors.right ? 1 : 2)
        onPaintedChanged: Qt.callLater(overlay.updateSurface)
        notices: overlay.notices
        atTop: overlay.atTop
        closeLeft: overlay.anchors.left
    }
}
