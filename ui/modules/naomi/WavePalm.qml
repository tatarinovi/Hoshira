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
            +" C"+p(-18,37,-33,36)+p(-18,42,-35,46)+p(-17,43,-31,45)
            +" Q"+p(-16,45,-26,43)+p(-15,46,-20,36)
            +" Q"+p(-14,47,-15,32)+p(-14,49,-16,43)
            // Index, middle, ring and little finger. Preserve the stagger
            // of the tips and bend the last phalanges slightly inwards.
            +" L"+p(-10,64,-18,61)
            +" C"+p(-6,71,-19,80)+p(5,87,-13,80)+p(7,84,-12,72)
            +" L"+p(4,77,-8,45)
            +" L"+p(-3,62,-7,44)+" L"+p(12,79,-6,76)
            +" C"+p(16,83,-5,86)+p(19,80,1,87)+p(15,74,1,77)
            +" L"+p(4,57,2,46)+" L"+p(15,68,6,72)
            +" C"+p(21,74,8,80)+p(24,70,13,80)+p(18,63,13,71)
            +" L"+p(10,48,11,43)+" L"+p(12,56,19,61)
            +" C"+p(13,61,23,68)+p(16,60,26,67)+p(16,54,25,60)
            +" Q"+p(14,42,21,48)+p(15,34,19,38)
            +" Q"+p(16,24,17,29)+p(14,18,16,22)+" Q11 8 11 -7 Z";
    }
    Shape {
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true
        ShapePath {
            strokeColor: "#321927"
            strokeWidth: 1.55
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
            fillColor: "#f9bba5"
            PathSvg {
                path: "M-11 11 Q-10 16 -4 17 Q-3 27 -13 31 L-15 35 Q-16 29 -11 11 Z"
                    +" M11 10 Q14 20 14 33 L6 32 Q13 26 11 10 Z"
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: "#e09a88"
            strokeWidth: 0.95
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M-11 33 Q-4 29 -2 22 M-4 36 Q6 34 13 39 M-5 8 Q1 6 8 7" }
        }
    }
}
