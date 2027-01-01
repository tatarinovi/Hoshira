pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

// Composite the wallpaper and tint before applying one antialiased mask.
// The low-resolution image stays fixed relative to the output during expansion.
Item {
    id: background
    property string path: ""
    property real outputWidth: width
    property real outputHeight: height
    property real offsetX: 0
    property real offsetY: 0
    property string material: Tokens.glassMaterial
    readonly property color tint: Tokens.glass
    property bool touchesLeft: false
    property bool touchesRight: false
    property int joinedEdge: 0
    property real radius: Tokens.radius
    // Edge flares need the same backdrop pixels as the capsule. Paint the
    // entire union in one pass instead of clipping it to the island rectangle.
    Loader {
        anchors.fill: parent
        sourceComponent: background.joinedEdge || Tokens.expressive || Tokens.liquidGlass ? attached : floating
    }
    Component {
        id: attached
        Glass {
            material: background.material
            radius: background.radius
            joinedEdge: background.joinedEdge
            touchesLeft: background.touchesLeft
            touchesRight: background.touchesRight
            compositeWallpaper: !Tokens.expressive && !Tokens.liquidGlass
            offset: Qt.point(background.offsetX, background.offsetY)
            wallpaper: GlassWallpaper {
                visible: false
                enabledSource: !Tokens.expressive && !Tokens.liquidGlass
                width: background.outputWidth
                height: background.outputHeight
                path: background.path
            }
        }
    }
    Component {
        id: floating
        CardBackdrop {
            id: card
            radius: background.radius
            fill: software ? background.tint : Tokens.panel
            GlassWallpaper {
                id: picture
                x: -background.offsetX
                y: -background.offsetY
                width: background.outputWidth
                height: background.outputHeight
                path: background.path
            }
            Glass {
                anchors.fill: parent
                visible: !card.software
                material: background.material
                radius: 0
                corner: background.radius
                masked: true
                wallpaper: picture
                offset: Qt.point(background.offsetX, background.offsetY)
            }
        }
    }
}
