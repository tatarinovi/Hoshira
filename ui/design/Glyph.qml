pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "GlyphPaths.js" as Icons

// Optical centre (12,12) and a common stroke for the shell's vector symbols.
Item {
    id: glyph
    required property string kind
    property int size: Tokens.glyph
    property bool muted: false
    property color ink: muted ? Tokens.muted : Tokens.text
    property real stroke: 1.85
    implicitWidth: size
    implicitHeight: size
    readonly property string outline: Icons.path(kind, muted)
    Shape {
        anchors.centerIn: parent
        width: 24
        height: 24
        scale: Math.min(glyph.width, glyph.height) / 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: glyph.stroke
            strokeColor: glyph.ink
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: glyph.outline }
        }
    }
}
