pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import "../../design"
import "../../services"

FocusScope {
    id: strip
    required property CoreLink link
    required property string output
    signal dismiss()
    signal failed(string message)
    readonly property int padding: Tokens.gap + 5
    readonly property real available: Math.max(1, Math.min(1630, width * 0.81) - 2 * padding)
    readonly property int slots: Math.max(1, Math.min(7, Math.floor(available / 130)))
    readonly property int thumbWidth: Math.max(1, Math.floor((available + padding) / slots) - padding)
    readonly property int thumbHeight: Math.round(thumbWidth * 0.46)
    property bool keyboardChoice: false
    property string pending: ""

    Component.onCompleted: {
        forceActiveFocus();
        gallery.load();
    }
    function shared(path: string): bool {
        return link.wallpapers["*"] === path && Object.keys(link.wallpapers).length === 1;
    }
    function choose(path: string): void {
        if (!link.ready || pending) return;
        if (shared(path)) {
            dismiss();
            return;
        }
        pending = path;
        gallery.save(path, true);
    }
    Keys.onEscapePressed: dismiss()
    Keys.onReturnPressed: (list.currentItem as Thumbnail)?.click()
    Keys.onEnterPressed: (list.currentItem as Thumbnail)?.click()
    Keys.onLeftPressed: { keyboardChoice = true; list.decrementCurrentIndex(); }
    Keys.onRightPressed: { keyboardChoice = true; list.incrementCurrentIndex(); }
    Connections {
        target: strip.link
        function onErrorMessageChanged(): void {
            if (strip.pending && strip.link.errorMessage)
                strip.failed("Не удалось установить обои");
        }
        function onWallpapersChanged(): void {
            if (strip.pending && strip.shared(strip.pending)) strip.dismiss();
        }
        function onReadyChanged(): void {
            if (!strip.link.ready) strip.dismiss();
        }
    }
    WallpaperGallery {
        id: gallery
        link: strip.link
        output: strip.output
        onFailed: message => strip.failed(message)
        onListed: paths => {
            list.model = paths;
            list.currentIndex = Math.max(0, paths.indexOf(current));
            list.positionViewAtIndex(list.currentIndex, ListView.Center);
            reveal.start();
        }
    }

    MouseArea { anchors.fill: parent; onClicked: strip.dismiss() }
    PopupSurface {
        id: glass
        color: Tokens.glass
        radius: Tokens.radius + 8
        visible: list.count > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.islandHeight + 3 * Tokens.gap
        width: Math.min(list.count, strip.slots) * (strip.thumbWidth + strip.padding) + strip.padding
        height: strip.thumbHeight + 2 * strip.padding
        NumberAnimation {
            id: reveal
            target: glass
            property: "opacity"
            from: 0; to: 1
            duration: Tokens.fade
            easing.type: Easing.OutCubic
        }
        transform: Translate { y: (1 - glass.opacity) * 12 }
        MouseArea { anchors.fill: parent }
        ListView {
            id: list
            objectName: "wallpaperStrip"
            anchors.fill: parent
            anchors.margins: strip.padding
            clip: true
            orientation: ListView.Horizontal
            spacing: strip.padding
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: false
            highlightMoveDuration: Tokens.fade
            delegate: Thumbnail {}
            WheelHandler {
                onWheel: event => {
                    const delta = event.pixelDelta.y || event.pixelDelta.x
                        || (event.angleDelta.y || event.angleDelta.x) * (strip.thumbWidth + strip.padding) / 120;
                    list.contentX = Math.max(0, Math.min(list.contentWidth - list.width, list.contentX - delta));
                    event.accepted = true;
                }
            }
        }
    }

    component Thumbnail: AbstractButton {
        id: tile
        required property string modelData
        width: strip.thumbWidth
        height: strip.thumbHeight
        focusPolicy: Qt.NoFocus
        Accessible.name: modelData.split("/").pop()
        hoverEnabled: true
        enabled: picture.status === Image.Ready
        onClicked: strip.choose(modelData)
        onHoveredChanged: if (hovered) strip.keyboardChoice = false
        readonly property bool cursor: strip.keyboardChoice ? ListView.isCurrentItem : hovered
        readonly property bool rounded: GraphicsInfo.api !== GraphicsInfo.Software
        contentItem: Item {
            Rectangle {
                id: mask
                anchors.fill: parent
                radius: tile.rounded ? Tokens.radius : 0
                visible: false
                layer.enabled: tile.rounded
            }
            Image {
                id: picture
                anchors.fill: parent
                source: gallery.fileUrl(tile.modelData)
                sourceSize: Qt.size(512, 288)
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                clip: true
                layer.enabled: tile.rounded
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: mask
                }
            }
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                radius: mask.radius
                border.width: tile.modelData === gallery.current || tile.cursor ? 2 : 0
                border.color: tile.modelData === gallery.current ? Tokens.accent : Tokens.text
            }
        }
    }
}
