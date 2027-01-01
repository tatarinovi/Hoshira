pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import "../../design"
import "../../services"

FocusScope {
    id: strip
    readonly property alias stripSurface: glass
    readonly property alias layerSurface: layerInspector
    required property CoreLink link
    required property LayerPlan plan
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
        plan.open(output);
        gallerySource.load();
    }
    Component.onDestruction: if (plan) plan.opened = false
    function shared(path: string): bool {
        return link.wallpapers["*"] === path && Object.keys(link.wallpapers).length === 1;
    }
    function choose(path: string): void {
        if (!link.ready || pending || maskEditor.active) return;
        if (shared(path)) {
            dismiss();
            return;
        }
        pending = path;
        gallerySource.save(path, true);
    }
    Keys.onEscapePressed: {
        if (maskEditor.active) (maskEditor.item as LayerMaskEditor)?.cancel();
        else dismiss();
    }
    Keys.onReturnPressed: if (!maskEditor.active) (list.currentItem as Thumbnail)?.click()
    Keys.onEnterPressed: if (!maskEditor.active) (list.currentItem as Thumbnail)?.click()
    Keys.onLeftPressed: { if (maskEditor.active) return; keyboardChoice = true; list.decrementCurrentIndex(); }
    Keys.onRightPressed: { if (maskEditor.active) return; keyboardChoice = true; list.incrementCurrentIndex(); }
    Connections {
        target: strip.link
        function onErrorMessageChanged(): void {
            if (strip.pending && strip.link.errorMessage)
                strip.failed(Tr.t("wallpaperStrip.failedInstallWallpaper"));
        }
        function onWallpapersChanged(): void {
            if (strip.pending && strip.shared(strip.pending)) strip.dismiss();
        }
        function onReadyChanged(): void {
            if (!strip.link.ready) strip.dismiss();
        }
    }
    WallpaperGallery {
        id: gallerySource
        link: strip.link
        output: strip.output
        onFailed: message => galleryProblem.text = message
        onListed: paths => {
            list.model = paths;
            list.currentIndex = Math.max(0, paths.indexOf(current));
            list.positionViewAtIndex(list.currentIndex, ListView.Center);
            reveal.start();
        }
    }

    MouseArea { anchors.fill: parent; onClicked: strip.dismiss() }
    GlassWallpaper {
        id: lensSource
        visible: false
        anchors.fill: parent
        enabledSource: Tokens.glassMaterial === "lens"
        path: strip.link.wallpapers[strip.output] ?? strip.link.wallpapers["*"] ?? ""
    }
    Glass {
        id: glass
        wallpaper: lensSource
        border.width: !Tokens.liquidGlass && material === "classic" ? 1 : 0
        border.color: Qt.alpha(Tokens.accent, 0.16)
        radius: Tokens.corner(20)
        visible: !maskEditor.active && list.count > 0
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
            duration: Tokens.wallpaperStrip
            easing.type: Easing.OutCubic
        }
        readonly property real lensOffset: (1 - opacity) * 12
        transform: Translate { y: glass.lensOffset }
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
            highlightMoveDuration: Tokens.wallpaperStrip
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

    Loader {
        id: maskEditor
        objectName: "maskEditorLoader"
        active: false
        visible: active
        focus: active
        anchors.fill: parent
        z: 10
        sourceComponent: LayerMaskEditor {
            layers: strip.plan.layers
            onDismiss: {
                maskEditor.active = false;
                strip.forceActiveFocus();
            }
        }
    }
    LayerInspector {
        id: layerInspector
        visible: !maskEditor.active
        enabled: !strip.pending && !maskEditor.active
        onEditMask: maskEditor.active = true
        plan: strip.plan
        wallpaper: lensSource
        anchors.right: parent.right
        anchors.rightMargin: 24
        y: Math.max(12, (glass.y - height) / 2)
        width: Math.min(364, strip.width - 48)
        maxHeight: Math.max(100, glass.y - 24)
    }
    Text {
        id: galleryProblem
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 48
        color: Tokens.text
        font.family: Tokens.uiFont
        style: Text.Outline
        styleColor: Tokens.panel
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
            WallpaperPreview {
                id: picture
                anchors.fill: parent
                gallery: gallerySource
                original: tile.modelData
                sourceSize: Qt.size(512, 288)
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
                border.width: tile.modelData === gallerySource.current || tile.cursor ? 2 : 0
                border.color: tile.modelData === gallerySource.current ? Tokens.accent : Tokens.text
            }
        }
    }
}
