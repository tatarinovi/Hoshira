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
    property int joinedEdge: 0
    // Plain tonal cards need no texture or effect to clip their fill.
    property bool flat: false
    readonly property bool direct: software || flat
    property real leftCorner: radius
    property real rightCorner: radius

    Rectangle {
        id: composition
        anchors.fill: parent
        color: backdrop.fill
        radius: backdrop.direct ? backdrop.radius : 0
        topLeftRadius: backdrop.joinedEdge === 1 ? 0 : Math.min(radius, backdrop.leftCorner)
        topRightRadius: backdrop.joinedEdge === 1 ? 0 : Math.min(radius, backdrop.rightCorner)
        bottomLeftRadius: backdrop.joinedEdge === -1 ? 0 : Math.min(radius, backdrop.leftCorner)
        bottomRightRadius: backdrop.joinedEdge === -1 ? 0 : Math.min(radius, backdrop.rightCorner)
        clip: true
        layer.enabled: !backdrop.direct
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
        topLeftRadius: backdrop.joinedEdge === 1 ? 0 : Math.min(radius, backdrop.leftCorner)
        topRightRadius: backdrop.joinedEdge === 1 ? 0 : Math.min(radius, backdrop.rightCorner)
        bottomLeftRadius: backdrop.joinedEdge === -1 ? 0 : Math.min(radius, backdrop.leftCorner)
        bottomRightRadius: backdrop.joinedEdge === -1 ? 0 : Math.min(radius, backdrop.rightCorner)
        antialiasing: true
        color: "white"
        layer.enabled: !backdrop.direct
        visible: false
    }
}
