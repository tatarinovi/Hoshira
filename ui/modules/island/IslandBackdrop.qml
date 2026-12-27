pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

// Composite the wallpaper and tint before applying one antialiased mask.
// The low-resolution image stays fixed relative to the output during expansion.
CardBackdrop {
    id: background
    property string path: ""
    property real outputWidth: width
    property real outputHeight: height
    property real offsetX: 0
    property real offsetY: 0
    readonly property url builtin: Qt.resolvedUrl("../../assets/dusk.png")
    readonly property url requested: path ? "file://" + path.split("/").map(s => encodeURIComponent(s)).join("/") : builtin
    property url failedSource: ""
    readonly property color tint: Tokens.glass
    fill: software ? tint : Tokens.panel
    Image {
        id: wallpaper
        x: -background.offsetX
        y: -background.offsetY
        width: background.outputWidth
        height: background.outputHeight
        source: background.software ? "" : background.failedSource === background.requested ? background.builtin : background.requested
        sourceSize: Qt.size(Math.max(1,Math.round(width/24)), Math.max(1,Math.round(height/24)))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
        smooth: true
        onStatusChanged: if (status === Image.Error) background.failedSource = source
    }
    Rectangle {
        anchors.fill: parent
        visible: !background.software
        color: background.tint
    }
}
