pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

// Одинаковый пейзаж в двух режимах. При перетаскивании меняется только образец.
ActionButton {
    id: sample
    required property bool mono
    required property int kelvin
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: 104 + Tokens.delta
    leftPadding: 0
    rightPadding: 0
    background: Item {}
    Accessible.role: Accessible.RadioButton
    Accessible.checked: selected

    contentItem: Canvas {
        id: scene
        readonly property int temperature: sample.mono ? 6500 : sample.kelvin
        readonly property int corner: Tokens.radius
        onTemperatureChanged: requestPaint()
        onCornerChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        function tint(r: real, g: real, b: real): color {
            const gray = 0.299 * r + 0.587 * g + 0.114 * b;
            const t = temperature / 100;
            return sample.mono ? Qt.rgba(gray, gray, gray, 1) : Qt.rgba(r,
                g * (99.47 * Math.log(t) - 161.12) / 254.11,
                b * (138.52 * Math.log(t - 10) - 305.04) / 250.04, 1);
        }
        onPaint: {
            if (width < 1 || height < 1) return;
            const c = getContext("2d");
            c.reset();
            c.beginPath();
            c.roundedRect(0, 0, width, height, corner, corner);
            c.clip();
            const sky = c.createLinearGradient(0, 0, 0, height * 0.75);
            sky.addColorStop(0, tint(0.22, 0.26, 0.60));
            sky.addColorStop(0.58, tint(0.95, 0.62, 0.66));
            sky.addColorStop(1, tint(1, 0.84, 0.54));
            c.fillStyle = sky;
            c.fillRect(0, 0, width, height);
            c.fillStyle = tint(1, 1, 1);
            c.beginPath();
            c.arc(width * 0.68, height * 0.4, height * 0.21, 0, 2 * Math.PI);
            c.fill();
            c.scale(width, height);
            c.fillStyle = tint(0.38, 0.34, 0.62);
            c.beginPath();
            c.moveTo(0, 0.66);
            c.lineTo(0.28, 0.31);
            c.lineTo(0.61, 0.6);
            c.lineTo(0.84, 0.4);
            c.lineTo(1, 0.48);
            c.lineTo(1, 1);
            c.lineTo(0, 1);
            c.fill();
            c.fillStyle = tint(0.10, 0.13, 0.26);
            c.beginPath();
            c.moveTo(0, 0.42);
            c.bezierCurveTo(0.38, 0.71, 0.65, 0.86, 1, 0.35);
            c.lineTo(1, 1);
            c.lineTo(0, 1);
            c.fill();
        }
        RowLayout {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
            PageText { Layout.fillWidth: true; text: sample.text; font.weight: Font.DemiBold; color: "white" }
            Glyph { visible: sample.selected; kind: "check"; ink: "white"; size: 16 }
        }
        Rectangle {
            anchors.fill: parent
            radius: scene.corner
            color: Qt.alpha("white", sample.hovered ? 0.08 : 0)
            border.color: sample.visualFocus ? Tokens.text : Tokens.accent
            border.width: sample.selected || sample.visualFocus ? 2 : 0
        }
    }
}
