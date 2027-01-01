pragma ComponentBehavior: Bound
import QtQuick

// Always crop against the full wallpaper viewport, never the widget rectangle.
Image {
    required property Item viewport
    required property real offsetX
    required property real offsetY
    x: -offsetX
    y: -offsetY
    width: viewport.width
    height: viewport.height
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    sourceSize: Qt.size(Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
                        Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
}
