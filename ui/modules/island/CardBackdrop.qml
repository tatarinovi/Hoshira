pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "../../design"

// Mask the finished background only. Controls and popups stay outside the layer.
Item {
    id: backdrop
    default property alias layers: composition.data
    property color fill: Tokens.surface
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    property real radius: Tokens.radius

    Rectangle {
        id: composition
        anchors.fill: parent
        color: backdrop.fill
        radius: backdrop.software ? backdrop.radius : 0
        clip: true
        layer.enabled: !backdrop.software
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: roundedMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }
    Rectangle {
        id: roundedMask
        anchors.fill: parent
        radius: backdrop.radius
        antialiasing: true
        color: "white"
        layer.enabled: !backdrop.software
        visible: false
    }
}
