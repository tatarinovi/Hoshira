pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

Item {
    id: chart
    required property var rows
    readonly property real step: width / Math.max(1, rows.length)
    readonly property real peak: Math.max(1,...rows.map(r => r.rain ?? 0))
    readonly property real low: Math.min(...rows.map(r => r.temperature))
    readonly property real high: Math.max(...rows.map(r => r.temperature))
    function level(t: real): real {
        return 26 + (height-146) * (high === low ? 0.5 : (high-t)/(high-low));
    }
    Canvas {
        id: curve
        anchors.fill: parent
        readonly property color ink: Tokens.accent
        readonly property var points: chart.rows
        onPointsChanged: requestPaint()
        onInkChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            if (!points.length) return;
            const dx=chart.step, floor=height-104;
            let y=chart.level(points[0].temperature);
            c.beginPath(); c.moveTo(dx/2,y);
            for (let i=1;i<points.length;i++) {
                const v=chart.level(points[i].temperature);
                c.bezierCurveTo(i*dx,y,i*dx,v,(i+.5)*dx,v);
                y=v;
            }
            c.strokeStyle=ink; c.lineWidth=2.5; c.stroke();
            c.lineTo((points.length-.5)*dx,floor); c.lineTo(dx/2,floor);
            c.closePath();
            const fill=c.createLinearGradient(0,18,0,floor);
            fill.addColorStop(0,Qt.alpha(ink,.32)); fill.addColorStop(1,Qt.alpha(ink,0));
            c.fillStyle=fill; c.fill();
        }
    }
    Repeater {
        model: chart.rows
        Item {
            id: hour
            required property var modelData
            required property int index
            width: chart.step
            height: chart.height
            x: index*width
            readonly property real point: chart.level(modelData.temperature)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: hour.point
                width: 1; height: Math.max(0,hour.height-106-y)
                color: Qt.alpha(Tokens.accent,.18)
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: hour.point-4
                width: 8; height: 8; radius: 4
                color: Tokens.accent
            }
            IslandLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                y: hour.point-27
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.body
                text: hour.modelData.temperature+"°"
            }
            WeatherMark {
                anchors.horizontalCenter: parent.horizontalCenter
                y: hour.height-99
                code: hour.modelData.code
                night: hour.modelData.night
            }
            IslandLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                y: hour.height-67
                font.family: Tokens.numberFont
                text: hour.modelData.time
            }
            IslandLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                y: hour.height-41
                color: hour.modelData.rain ? Tokens.secondaryAccent : Tokens.muted
                font.pixelSize: Tokens.caption
                text: hour.modelData.rain === null ? "—" : String(hour.modelData.rain).replace(".",",")
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: parent.width * .46
                height: Math.round(21*(hour.modelData.rain ?? 0)/chart.peak)
                radius: 3
                color: Tokens.secondaryAccent
            }
        }
    }
}
