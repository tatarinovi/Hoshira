pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "../../design"

Item {
    id: scene
    anchors.fill: parent
    required property url picture
    property bool banner: false
    readonly property bool ready: image.status === Image.Ready
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: Tokens.radius
        visible: false
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
    }
    Item {
        anchors.fill: parent
        layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
        }
        Image {
            id: image
            anchors.fill: parent
            source: scene.picture
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
        }
        Rectangle {
            anchors.fill: parent
            visible: !scene.banner
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: Math.max(0,1 - 50 / Math.max(1,scene.height)); color: Qt.alpha(Tokens.panel,0) }
                GradientStop { position: 1; color: Qt.alpha(Tokens.panel,0.96) }
            }
        }
    }
}
