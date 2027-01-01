pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../design"

Popup {
    id: popup
    required property bool atTop
    property Image wallpaper: null
    function present(anchor: Item): void {
        parent = anchor;
        open();
    }
    popupType: Popup.Item
    focus: true
    modal: true
    dim: false
    margins: Tokens.edgeGap
    padding: Tokens.expressive ? 18 : 16
    width: Math.min((Tokens.expressive ? 464 : 414) + (Tokens.expressive ? 22 : 14) * Math.max(0, Tokens.delta), parent.Screen.width - 16)
    height: Math.min(460, parent.Screen.height - 112)
    x: (parent.width - width) / 2
    // Keep scale fixed. Qt positions the popup once using the entry scale.
    // The trigger can be a small icon centered inside a taller panel.
    property real panelExtent: parent.height
    property var anchorPill: null
    readonly property real bridge: Tokens.edgeAttached ? Math.min(16, Tokens.corner(12)) : Tokens.gap
    readonly property real clearance: bridge + (panelExtent - parent.height) / 2
    readonly property Item surface: visible ? background?.parent ?? null : null
    // A layer resize and a D-Bus menu reply can both arrive after aboutToShow.
    // Fade from the later of those two events, retaining the current alpha on reversal.
    property bool contentReady: true
    readonly property bool fits: !!surface && !!surface.Window.window
        && surface.Window.window.height >= height + panelExtent + clearance
    property bool closing: false
    onAboutToShow: {
        closing = false;
        // Popup restores the pre-transition opacity after exit. Reset before remapping.
        opacity = Qt.binding(() => Math.min(reveal, available));
    }
    onAboutToHide: {
        closing = true;
        reveal = opacity;
    }
    property real reveal: 0
    property real available: fits && contentReady ? 1 : 0
    Behavior on available {
        id: preparation
        enabled: preparation.targetValue === 1
        NumberAnimation { duration: Tokens.menuReveal; easing.type: Easing.OutQuad }
    }
    // Wayland blur is binary. Drop the region before the first exit frame,
    // while glass still covers it. Never re-enable it on Qt's opacity reset.
    readonly property bool blurVisible: !Tokens.expressive && fits && contentReady && (Tokens.liquidGlass ? opacity > 0.02 : !closing && opacity >= 0.85)
    readonly property real slide: Tokens.reducedMotion || Tokens.edgeAttached ? 0 : (1 - opacity) * 3
    y: atTop ? parent.height + clearance - slide : slide - height - clearance
    // The bridge and both touch points share the same tangent coordinates.
    readonly property real contactX: neck.origin + neck.x
    readonly property real contactWidth: neck.visible ? neck.width : 0
    background: Glass {
        contact: Qt.vector4d(neck.x, neck.width, popup.atTop ? popup.bridge/2 : -popup.bridge/2,
                             neck.visible ? 1 : 0)
        wallpaper: popup.wallpaper
        radius: Tokens.expressive ? Tokens.corner(28) : Tokens.radius
        // A concave fillet joins the two flat spans. Never draw over either
        // rounded end, even when Qt clamps a menu at an output boundary.
        Item {
            id: neck
            readonly property var pill: popup.anchorPill
            readonly property real origin: popup.surface?.x ?? 0
            readonly property real inset: Math.min(Tokens.corner(popup.panelExtent / 2), popup.panelExtent / 2)
            readonly property real end: Math.min(parent.width - parent.radius,
                (pill?.x ?? 0) + (pill?.width ?? 0) - origin - inset)
            visible: Tokens.edgeAttached && !!pill && width > height && height > 0
            x: Math.max(parent.radius, (pill?.x ?? 0) - origin + inset)
            width: Math.max(0, end - x)
            height: popup.bridge
            y: popup.atTop ? -height : parent.height
            Glass {
                anchors.centerIn: parent
                height: parent.height
                width: Math.max(0, parent.width - height)
                radius: 0
                joinedEdge: 2
                bridgeUv: Qt.vector4d((neck.origin + neck.x - (neck.pill?.x ?? 0) + Tokens.edgeReach)
                                      / Math.max(1, (neck.pill?.width ?? 0) + 2*Tokens.edgeReach),
                                      neck.width / Math.max(1, (neck.pill?.width ?? 0) + 2*Tokens.edgeReach),
                                      neck.x / Math.max(1, popup.width), neck.width / Math.max(1, popup.width))
                bridgeTop: popup.atTop
                wallpaper: popup.wallpaper
                offset: Qt.point(neck.origin + neck.x + x, (popup.surface?.y ?? 0) + neck.y)
            }
        }
        offset: Qt.point(popup.surface?.x ?? 0, popup.surface?.y ?? 0)
    }
    enter: Transition {
        NumberAnimation { target: popup; property: "reveal"; to: 1; duration: Tokens.menuReveal; easing.type: Easing.OutQuad }
    }
    exit: Transition {
        NumberAnimation { target: popup; property: "reveal"; to: 0; duration: Tokens.menuFade; easing.type: Easing.OutQuad }
    }
}
