pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../design"

Item {
    id: mark
    required property color background
    implicitWidth: 42
    implicitHeight: 34
    readonly property bool animating: visible && !!Window.window?.visible
        && Window.window?.visibility !== Window.Minimized && !Tokens.reducedMotion
    Accessible.ignored: true

    // Keep the paths static. Only the small star items change during a twinkle.
    component Star: Shape {
        id: star
        required property point center
        required property size radii
        required property real angle
        required property int delay
        required property int period
        property real dim: 0
        readonly property real phase: mark.animating ? dim : 0
        x: center.x - 100
        y: center.y - 100
        width: 200
        height: 200
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.x: 100
            origin.y: 100
            xScale: star.radii.width / 100
            yScale: star.radii.height / 100
        }
        opacity: 1 - Math.max(0, phase)
        rotation: angle + (angle > 30 ? -32 : 32) * phase
        scale: 1 - 0.68 * phase
        ShapePath {
            strokeWidth: -1
            fillColor: mark.background
            PathSvg { path: "M100 0 C113 71 129 87 200 100 C129 113 113 129 100 200 C87 129 71 113 0 100 C71 87 87 71 100 0 Z" }
        }
        SequentialAnimation on dim {
            running: mark.animating
            loops: Animation.Infinite
            onStopped: star.dim = 0
            PauseAnimation { duration: star.delay }
            NumberAnimation { from: 0; to: 1; duration: 440; easing.type: Easing.InOutSine }
            PauseAnimation { duration: 100 }
            NumberAnimation { from: 1; to: -0.24; duration: 490; easing.type: Easing.InOutSine }
            NumberAnimation { from: -0.24; to: 0; duration: 360; easing.type: Easing.InOutSine }
            PauseAnimation { duration: star.period - star.delay - 1390 }
        }
    }
    // Original 1024-unit artwork. Fit the ink bounds rather than the SVG margins.
    Item {
        anchors.centerIn: parent
        width: 1024
        height: 1024
        scale: Math.min(mark.width / 850, mark.height / 668)
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillColor: Tokens.text
                PathSvg { path: "M87 846 L313 276 L545 178 L425.26 480 L640.77 438 L705 276 L937 178 L711 748 L479 846 L602.3 535 L386.8 577 L319 748 Z" }
            }
        }
        Star { center: Qt.point(381,311); radii: Qt.size(19,22); angle: 46; delay: 2640; period: 8250 }
        Star { center: Qt.point(343,411); radii: Qt.size(36,41); angle: 17; delay: 1850; period: 7300 }
        Star { center: Qt.point(275,516); radii: Qt.size(22,20); angle: 57; delay: 4220; period: 8620 }
        Star { center: Qt.point(261,642); radii: Qt.size(62,84); angle: 37; delay:  360; period: 7050 }
        Star { center: Qt.point(518,505); radii: Qt.size(21,21); angle:  0; delay:  930; period: 7920 }
        Star { center: Qt.point(840,278); radii: Qt.size(19,23); angle: 44; delay: 2360; period: 9300 }
        Star { center: Qt.point(761,361); radii: Qt.size(66,78); angle: 17; delay: 3290; period: 6820 }
        Star { center: Qt.point(724,518); radii: Qt.size(39,42); angle: -17; delay: 5040; period: 8460 }
        Star { center: Qt.point(653,641); radii: Qt.size(22,26); angle: 28; delay: 5740; period: 7770 }
    }
}
