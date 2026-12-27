pragma ComponentBehavior: Bound
import QtQuick
import "../design"

Image {
    id: frame
    required property url builtin
    required property int softwareRadius
    signal settled()
    anchors.fill: parent
    opacity: 0
    cache: source === builtin
    sourceSize: cache ? Qt.size(-1, -1) : Qt.size(Math.max(1, Math.ceil(width * Screen.devicePixelRatio)), Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    retainWhileLoading: true
    onStatusChanged: if (status === Image.Ready || status === Image.Error) settled()

    // The software backend cannot render shaders. Smooth a smaller decode instead.
    property int cachedRadius: 40
    onSoftwareRadiusChanged: if (softwareRadius > 0) cachedRadius = softwareRadius
    Image {
        anchors.fill: parent
        visible: opacity > 0
        opacity: frame.softwareRadius ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Tokens.overviewMotion } }
        source: visible ? frame.source : ""
        sourceSize.width: Math.max(1, Math.round(width / Math.max(1, frame.cachedRadius / 2)))
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
    }
}
