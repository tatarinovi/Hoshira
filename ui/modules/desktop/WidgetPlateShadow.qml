pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

// Hollow silhouettes keep translucent widgets clear without a blur texture.
Item {
    id: shadow
    required property real corner
    required property bool soft
    Repeater {
        model: shadow.soft ? 4 : 1
        Shape {
            id: ring
            required property int index
            readonly property real pad: shadow.soft ? (index + 1) * 2 : 4
            anchors.fill: parent
            ShapePath {
                strokeWidth: -1
                fillRule: ShapePath.OddEvenFill
                fillColor: Qt.rgba(0, 0, 0, shadow.soft ? 0.075 - ring.index * 0.018 : 0.32)
                PathRectangle {
                    x: shadow.soft ? -ring.pad : 0
                    y: shadow.soft ? -ring.pad / 2 : 0
                    width: shadow.width + (shadow.soft ? ring.pad * 2 : ring.pad)
                    height: shadow.height + (shadow.soft ? ring.pad * 2 : ring.pad)
                    radius: shadow.corner + (shadow.soft ? ring.pad : 0)
                }
                PathRectangle {
                    x: 0
                    y: 0
                    width: shadow.width
                    height: shadow.height
                    radius: shadow.corner
                }
            }
        }
    }
}
