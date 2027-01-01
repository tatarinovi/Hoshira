pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: glass
    property string material: Tokens.glassMaterial
    property color tint: Tokens.glass
    property Image wallpaper: null
    // Top left of the glass in the wallpaper item's logical coordinates.
    property point offset: Qt.point(x, y)
    // IslandBackdrop clips the finished composition once, including its wallpaper.
    property bool masked: false
    // 1 top, -1 bottom, 2 both. The shader and software path share the join.
    property int joinedEdge: 0
    topLeftRadius: joinedEdge > 0 ? 0 : radius
    topRightRadius: topLeftRadius
    bottomLeftRadius: joinedEdge === -1 || joinedEdge === 2 ? 0 : radius
    bottomRightRadius: bottomLeftRadius
    property real corner: radius
    radius: Tokens.radius
    color: surface.item && (surface.item as ShaderEffect).status !== ShaderEffect.Error ? "transparent" : tint

    Loader {
        id: surface
        anchors.fill: parent
        active: glass.material !== "classic" && GraphicsInfo.api !== GraphicsInfo.Software
        sourceComponent: ShaderEffect {
            readonly property real variantId: glass.material === "frost" ? 1 : glass.material === "lens" ? 2 : glass.material === "glow" ? 4 : 3
            readonly property real joinSide: glass.joinedEdge
            readonly property vector2d extent: Qt.vector2d(width, height)
            readonly property real rounding: glass.corner
            readonly property real clipped: glass.masked ? 1 : 0
            readonly property real lightMode: Tokens.light ? 1 : 0
            readonly property color pigment: glass.tint
            readonly property color primary: Tokens.accent
            readonly property color secondary: Tokens.secondaryAccent
            HoverHandler {
                id: pointer
                enabled: !Tokens.reducedMotion && glass.material !== "glow"
                blocking: false
            }
            readonly property point glint: pointer.enabled && pointer.hovered ? pointer.point.position : Qt.point(-1000, -1000)
            readonly property var scene: glass.wallpaper
            // PreserveAspectCrop centres the painted image, which may exceed its item.
            readonly property vector4d mapping: glass.material === "lens" && scene?.status === Image.Ready
                ? Qt.vector4d(glass.offset.x + (scene.paintedWidth - scene.width) / 2,
                              glass.offset.y + (scene.paintedHeight - scene.height) / 2,
                              scene.paintedWidth, scene.paintedHeight)
                : Qt.vector4d(0, 0, 0, 0)
            fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
        }
    }
}
