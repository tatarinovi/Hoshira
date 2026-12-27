pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes

// The sheet only shows the back of the relaxed hand. Articulate the fingers
// in wrist space as the forearm turns. The cuff is drawn over the wrist.
Item {
    id: hand
    required property vector4d wrist
    required property real spread
    x: wrist.x*106 - wrist.y*468 + wrist.z
    y: wrist.y*106 + wrist.x*468 + wrist.w
    rotation: Math.atan2(wrist.y,wrist.x)*180/Math.PI
    transformOrigin: Item.TopLeft

    readonly property real open: spread*spread*(3-2*spread)
    function point(cx: real, cy: real, ox: real, oy: real): string {
        return " " + (cx+(ox-cx)*open) + " " + (cy+(oy-cy)*open);
    }
    readonly property string outline: {
        const p = hand.point;
        // Outside of the thumb and the web between thumb and index.
        return "M-11 -7 Q-11 6 -14 16 Q"+p(-16,25,-19,23)+p(-17,34,-27,31)
            +" C"+p(-18,37,-34,36)+p(-18,42,-37,45)+p(-17,43,-31,44)
            +" Q"+p(-16,45,-26,43)+p(-15,46,-20,36)
            +" Q"+p(-14,47,-15,31)+p(-14,49,-16,43)
            // Index, middle, ring and little finger. Preserve the stagger
            // of the tips and bend the last phalanges slightly inwards.
            +" L"+p(-10,64,-20,68)
            +" C"+p(-6,71,-21,79)+p(5,87,-15,80)+p(7,84,-13,72)
            +" Q"+p(8,82,-10,60)+p(4,77,-7,45)
            +" L"+p(-3,62,-6,44)+" L"+p(12,79,-6,77)
            +" C"+p(16,83,-6,86)+p(19,80,1,87)+p(15,74,2,77)
            +" L"+p(4,57,3,46)+" L"+p(15,68,10,73)
            +" C"+p(21,74,12,81)+p(24,70,18,80)+p(18,63,17,71)
            +" L"+p(10,48,12,43)+" L"+p(12,56,23,64)
            +" C"+p(13,61,26,70)+p(16,60,31,68)+p(16,54,28,61)
            +" Q"+p(14,42,24,50)+p(15,34,19,38)
            +" Q"+p(16,24,17,29)+p(14,18,16,22)+" Q11 8 11 -7 Z";
    }
    Shape {
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true
        ShapePath {
            strokeColor: "#321927"
            strokeWidth: 1.7
            joinStyle: ShapePath.RoundJoin
            fillColor: "#ffdfcf"
            PathSvg { path: hand.outline }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: "#f3a18b"
            PathSvg { path: "M-10 -5 H10 V3 Q5 1 -11 7 Z" }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: "#f6b39a"
            PathSvg {
                path: "M-13 17 Q-7 14 -4 20 Q-3 26 -12 31 Q-16 28 -13 17 Z"
                    +" M14 21 Q15 29 11 34 Q1 29 9 24 Z"
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: "#d48576"
            strokeWidth: 1.1
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M-11 33 Q-4 29 -2 22 M-4 36 Q6 34 13 39 M-5 8 Q1 6 8 7" }
        }
    }
}
