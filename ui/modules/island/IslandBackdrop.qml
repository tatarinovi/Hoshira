pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

// Composite the wallpaper and tint before applying one antialiased mask.
// The low-resolution image stays fixed relative to the output during expansion.
CardBackdrop {
    id: background
    property string path: ""
    property real outputWidth: width
    property real outputHeight: height
    property real offsetX: 0
    property real offsetY: 0
    property string material: Tokens.glassMaterial
    readonly property color tint: Tokens.glass
    fill: Tokens.expressive || software ? tint : Tokens.panel
    flat: Tokens.expressive
    GlassWallpaper {
        id: picture
        enabledSource: !Tokens.expressive
        x: -background.offsetX
        y: -background.offsetY
        width: background.outputWidth
        height: background.outputHeight
        path: background.path
    }
    Glass {
        anchors.fill: parent
        visible: !background.software && !Tokens.expressive
        material: background.material
        radius: 0
        corner: background.radius
        masked: true
        joinedEdge: background.joinedEdge
        wallpaper: picture
        offset: Qt.point(background.offsetX, background.offsetY)
    }
}
