pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes


// Software fallback only. A pair of concave shoulders outside the surface. The curve is tangent
// to both the screen edge and the side of the attached panel.
Loader {
    id: join
    required property bool atTop
    property color ink: Tokens.glass
    property real reach: Math.min(Tokens.corner(12), Tokens.gap * 1.5)
    anchors.fill: parent
    active: Tokens.edgeAttached && visible && reach > 0
    sourceComponent: Item {
        component Shoulder: Shape {
            id: shoulder
            required property real span
            required property color pigment
            width: span
            height: span
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: shoulder.pigment
                startX: 0; startY: 0
                PathCubic {
                    x: shoulder.span; y: shoulder.span
                    control1X: shoulder.span * .552285; control1Y: 0
                    control2X: shoulder.span; control2Y: shoulder.span * .447715
                }
                PathLine { x: shoulder.span; y: 0 }
                PathLine { x: 0; y: 0 }
            }
        }
        transform: Scale { origin.y: join.height / 2; yScale: join.atTop ? 1 : -1 }
        Shoulder {
            span: join.reach
            pigment: join.ink
            x: -width
        }
        Shoulder {
            span: join.reach
            pigment: join.ink
            x: join.width
            transform: Scale { origin.x: join.reach / 2; xScale: -1 }
        }
    }
}
