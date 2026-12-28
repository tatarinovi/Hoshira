pragma ComponentBehavior: Bound
import QtQuick

CardBackdrop {
    id: scene
    anchors.fill: parent
    required property url picture
    property bool banner: false
    readonly property bool ready: image.status === Image.Ready
    fill: "#1a2230"

    Image {
        id: image
        anchors.fill: parent
        source: scene.picture
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }
    // Labels on photographs stay white in both themes.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: scene.banner ? Gradient.Horizontal : Gradient.Vertical
            GradientStop { position: 0; color: scene.banner ? "#96061019" : "#00061019" }
            GradientStop { position: scene.banner ? 0.44 : 0.54; color: scene.banner ? "#00061019" : "#0a061019" }
            GradientStop { position: 1; color: scene.banner ? "#00061019" : "#db061019" }
        }
    }
}
