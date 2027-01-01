pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: glass
    readonly property bool smoke: !Tokens.expressive && material === "glow"
    property bool shadow: true
    property bool followPointer: false
    readonly property real shadowPad: smoke && shadow && !masked && !joinedEdge && !compositeWallpaper
        && !contact.w && !Tokens.gamePauseMotion && corner > 0 ? 30 : 0
    readonly property color smokeTint: Qt.alpha(Tokens.light ? "#f1f2f5" : "#0f1013",
        Math.max(tint.a, Tokens.overviewActive && !compositeWallpaper ? .82 : .05))
    property string material: Tokens.glassMaterial
    property color tint: Tokens.glass
    property Image wallpaper: null
    // Top left of the glass in the wallpaper item's logical coordinates.
    property point offset: Qt.point(x, y)
    // IslandBackdrop clips the finished composition once, including its wallpaper.
    property bool masked: false
    // 1 top, -1 bottom, 2 double-ended popup bridge. The shader and software path share the join.
    property int joinedEdge: 0
    property bool touchesLeft: false
    property bool touchesRight: false
    readonly property real sideReach: (touchesLeft || touchesRight) && Math.abs(joinedEdge) === 1
        ? Math.min(flare, width / 2) : 0
    // Joined surfaces use one continuous contour, including the two flares.
    property vector4d contact: Qt.vector4d(0,0,0,0)
    property vector4d bridgeUv: Qt.vector4d(0,1,0,1)
    property bool bridgeTop: true
    property bool compositeWallpaper: false
    readonly property real flare: joinedEdge === 2 ? height / 2 : joinedEdge ? Math.min(Tokens.edgeReach, height / 2) : 0
    readonly property bool shaded: surface.item && (surface.item as ShaderEffect).status !== ShaderEffect.Error
    topLeftRadius: joinedEdge === 1 || (sideReach && touchesLeft) ? 0 : radius
    topRightRadius: joinedEdge === 1 || (sideReach && touchesRight) ? 0 : radius
    bottomLeftRadius: joinedEdge === -1 || (sideReach && touchesLeft) ? 0 : radius
    bottomRightRadius: joinedEdge === -1 || (sideReach && touchesRight) ? 0 : radius
    property real corner: radius
    radius: Tokens.radius
    color: shaded ? "transparent" : Tokens.expressive ? Tokens.surface : smoke ? smokeTint : tint
    EdgeJoin {
        atTop: glass.joinedEdge > 0
        sideLeft: glass.sideReach > 0 && glass.touchesLeft
        sideRight: glass.sideReach > 0 && glass.touchesRight
        ink: glass.color
        reach: glass.flare
        visible: !glass.shaded && glass.joinedEdge !== 0
    }

    EdgeJoin {
        atTop: false
        ink: glass.color
        reach: glass.flare
        visible: !glass.shaded && glass.joinedEdge === 2
    }

    Loader {
        id: surface
        anchors.fill: parent
        anchors.leftMargin: -glass.flare - glass.shadowPad
        anchors.rightMargin: -glass.flare - glass.shadowPad
        anchors.topMargin: glass.joinedEdge === -1 ? -glass.sideReach : -glass.shadowPad
        anchors.bottomMargin: glass.joinedEdge === 1 ? -glass.sideReach : -glass.shadowPad
        active: GraphicsInfo.api !== GraphicsInfo.Software && !(Tokens.liquidGlass && glass.tint.a === 0)
            && (glass.flare > 0 || glass.compositeWallpaper || (!Tokens.expressive && glass.material !== "classic"))
        sourceComponent: ShaderEffect {
            readonly property real halo: glass.shadowPad
            readonly property real variantId: Tokens.expressive || glass.material === "classic" ? 0 : glass.material === "frost" ? 1 : glass.material === "lens" ? 2 : glass.material === "glow" ? 4 : 3
            readonly property vector4d opening: glass.contact
            readonly property vector4d spans: glass.bridgeUv
            readonly property real orientation: glass.bridgeTop ? 1 : -1
            readonly property vector2d walls: Qt.vector2d(glass.touchesLeft ? glass.sideReach : 0,
                                                          glass.touchesRight ? glass.sideReach : 0)
            readonly property real shoulder: glass.flare
            readonly property real composite: glass.compositeWallpaper && !Tokens.expressive ? 1 : 0
            readonly property color fallback: Tokens.panel
            readonly property real joinSide: glass.joinedEdge
            readonly property vector2d extent: Qt.vector2d(width, height)
            readonly property real rounding: glass.corner
            readonly property real clipped: glass.masked ? 1 : 0
            readonly property real lightMode: Tokens.light ? 1 : 0
            readonly property color pigment: Tokens.expressive ? Tokens.surface : glass.smoke ? glass.smokeTint : glass.tint
            readonly property color primary: Tokens.accent
            readonly property color secondary: Tokens.secondaryAccent
            HoverHandler {
                id: pointer
                enabled: !Tokens.expressive && glass.material !== "classic" && !Tokens.reducedMotion && (!glass.smoke || glass.followPointer)
                blocking: false
            }
            readonly property point glint: pointer.enabled && pointer.hovered ? pointer.point.position
                : glass.smoke ? Qt.point(glass.width * .5 + halo, -glass.height * .4 + halo) : Qt.point(-1000, -1000)
            readonly property var scene: glass.wallpaper
            // PreserveAspectCrop centres the painted image, which may exceed its item.
            readonly property vector4d mapping: (glass.compositeWallpaper || glass.material === "lens") && scene?.status === Image.Ready
                ? Qt.vector4d(glass.offset.x - glass.flare + (scene.paintedWidth - scene.width) / 2,
                              glass.offset.y + surface.anchors.topMargin + (scene.paintedHeight - scene.height) / 2,
                              scene.paintedWidth, scene.paintedHeight)
                : Qt.vector4d(0, 0, 0, 0)
            fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
        }
    }
}
