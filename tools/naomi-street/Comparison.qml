pragma ComponentBehavior: Bound
import QtQuick
import "Strip.js" as Strip

Rectangle {
    id: stage
    property real phase: 0
    readonly property bool ready: stageSheet.status === Image.Ready && base.status === Image.Ready
        && first.good && second.good && onest.status === FontLoader.Ready
    implicitWidth: 960
    implicitHeight: 800
    gradient: Gradient {
        GradientStop { position: 0; color: "#d5d6eb" }
        GradientStop { position: .64; color: "#f1ebf2" }
        GradientStop { position: 1; color: "#c9c3db" }
    }
    FontLoader { id: onest; source: "Onest.ttf" }
    component Label: Text {
        font.family: onest.name
        font.pixelSize: 19
        font.weight: Font.Medium
        color: "#342840"
    }
    Row {
        x: 34; y: 22; spacing: 12
        Item {
            width: 29; height: 30
            Repeater {
                model: 2
                Rectangle {
                    required property int index
                    x: 1+index*10; y: 3+9*index
                    width: 15; height: 15; rotation: 29
                    color: "transparent"
                    radius: 3
                    border.width: 3
                    border.color: index ? "#9968bd" : "#683e8c"
                }
            }
        }
        Label { text: "Naomi"; font.pixelSize: 23; font.weight: Font.DemiBold }
        Label { text: "Street"; font.pixelSize: 23; color: "#715780" }
    }
    Label {
        anchors.right: parent.right
        anchors.rightMargin: 34
        y: 26
        font.pixelSize: 16
        color: "#675b77"
        text: qsTr("Цикл %1 с     ·     %2 кадров/с").arg(Strip.period / 1000).arg(1000 * Strip.frames / Strip.period)
    }
    Rectangle { x: 34; y: 66; width: parent.width-68; height: 1; color: "#29614579" }
    Rectangle { x: parent.width/2; y: 92; width: 1; height: 665; color: "#26614579" }

    // One texture and one phase for both copies. The stationary strip starts
    // below both hands, at an integer pixel in the original drawing and here.
    Image { id: stageSheet; visible: false; source: "idle.png"; cache: false }
    Image { id: base; visible: false; source: "base.png" }
    component Figure: Item {
        id: figure
        required property bool interpolate
        readonly property bool good: sprite.status !== ShaderEffect.Error
        readonly property int frame: Math.floor(stage.phase) % Strip.frames
        width: Strip.tileWidth
        height: Strip.height
        y: 80
        Rectangle {
            width: parent.width*.91; height: 13
            y: parent.height-14
            anchors.horizontalCenter: parent.horizontalCenter
            radius: 60
            color: "#1b412357"
        }
        ShaderEffect {
            id: sprite
            width: parent.width
            height: Strip.tileHeight
            property variant sheet: stageSheet
            property vector2d tile: Qt.vector2d(Strip.tileWidth, Strip.tileHeight)
            property vector2d atlasSize: Qt.vector2d(stageSheet.width, stageSheet.height)
            property vector4d frames: Qt.vector4d(figure.frame, (figure.frame+1) % Strip.frames,
                figure.interpolate ? stage.phase % 1 : 0, Strip.columns)
            fragmentShader: "atlas.frag.qsb"
        }
        Image { y: Strip.tileHeight; source: base.source }
        Label {
            y: parent.height+20
            anchors.horizontalCenter: parent.horizontalCenter
            text: figure.interpolate ? qsTr("С интерполяцией") : qsTr("Без интерполяции")
        }
    }
    Figure { id: first; x: stage.width/4-width/2; interpolate: false }
    Figure { id: second; x: stage.width*3/4-width/2; interpolate: true }
}
