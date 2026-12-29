pragma ComponentBehavior: Bound
import QtQuick

// Same small, cached texture for the island and lens on a given output.
Image {
    required property string path
    property bool enabledSource: true
    readonly property url builtin: Qt.resolvedUrl("../assets/dusk.png")
    readonly property url requested: path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : builtin
    property url failedSource: ""
    source: !enabledSource || GraphicsInfo.api === GraphicsInfo.Software ? "" : failedSource === requested ? builtin : requested
    sourceSize: Qt.size(Math.max(1, Math.round(width / 24)), Math.max(1, Math.round(height / 24)))
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    retainWhileLoading: true
    smooth: true
    onStatusChanged: if (status === Image.Error) failedSource = source
}
