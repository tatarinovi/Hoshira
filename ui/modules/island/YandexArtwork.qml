pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

CardBackdrop {
    id: root
    required property url picture
    property bool round: false
    property int resolution: 120
    property string placeholder: "music"
    readonly property bool ready: cover.ready
    readonly property alias image: cover
    radius: round ? Math.min(width, height) / 2 : Math.min(Tokens.radius, Math.round(height * 0.16))
    fill: Tokens.hover
    AlbumArt {
        id: cover
        anchors.fill: parent
        sourceSize: Qt.size(root.resolution, root.resolution)
        requestedSource: root.picture
        visible: ready
        property int retries: 0
        onRequestedSourceChanged: retries = 0
        Timer {
            interval: cover.retries === 0 ? 550 : 1500
            running: root.visible && cover.status === Image.Error && cover.retries < 2
                && /^https?:\/\//i.test(String(cover.requestedSource))
            onTriggered: {
                cover.retries++;
                cover.source = "";
                cover.source = cover.requestedSource;
            }
        }
    }
    YandexIcon {
        anchors.centerIn: parent
        visible: !cover.ready && !!root.placeholder
        kind: root.placeholder
        ink: Tokens.accent
        size: Math.max(0, Math.min(36, root.height * 0.42))
    }
}
