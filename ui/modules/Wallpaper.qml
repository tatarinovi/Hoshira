pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import "../design"

Item {
    id: root
    required property string path
    required property int radius
    readonly property url builtin: Qt.resolvedUrl("../assets/dusk.png")
    readonly property url requested: path ? "file://" + path.split("/").map(s => encodeURIComponent(s)).join("/") : builtin
    readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
    property url failedSource: ""
    property bool pauseMotion: false
    readonly property bool reducedMotion: pauseMotion || Tokens.reducedMotion
    property real amount: radius / 64
    Behavior on amount {
        enabled: !root.reducedMotion
        NumberAnimation {
            duration: Tokens.overviewMotion
            easing.type: Easing.InOutQuad
        }
    }

    // The lower frame remains opaque. Once a transition starts it completes,
    // then we load only the latest request into the free slot.
    property Image front: first
    readonly property Image nextFrame: front === first ? second : first
    readonly property bool transitioning: dissolve.running
    Component.onCompleted: prepare()
    onRequestedChanged: {
        failedSource = "";
        Qt.callLater(prepare);
    }
    function prepare(): void {
        if (transitioning) return;
        const target = failedSource === requested ? builtin : requested;
        if (target === front.source) {
            nextFrame.source = "";
            return;
        }
        nextFrame.source = target;
        if (nextFrame.status === Image.Error && target !== builtin) {
            failedSource = requested;
            Qt.callLater(prepare);
        } else if (nextFrame.status === Image.Ready) {
            if (front.source.toString() && !reducedMotion && Tokens.wallpaperMotion) dissolve.start();
            else commit();
        }
    }
    function commit(): void {
        const old = front;
        nextFrame.opacity = 1;
        front = nextFrame;
        old.opacity = 0;
        old.source = "";
        Qt.callLater(prepare);
    }
    NumberAnimation {
        id: dissolve
        target: root.nextFrame
        property: "opacity"
        from: 0; to: 1
        duration: Tokens.wallpaperMotion
        easing.type: Easing.InOutCubic
        onFinished: root.commit()
    }
    onReducedMotionChanged: if (reducedMotion && dissolve.running) dissolve.complete()
    Item {
        anchors.fill: parent
        // Blur the composition once, including while both frames are visible.
        layer.enabled: !root.software && root.amount > 0
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 64
            blur: root.amount
        }
        WallpaperFrame {
            id: first
            builtin: root.builtin
            softwareRadius: root.software ? root.radius : 0
            z: root.front === first ? 0 : 1
            onSettled: Qt.callLater(root.prepare)
        }
        WallpaperFrame {
            id: second
            builtin: root.builtin
            softwareRadius: root.software ? root.radius : 0
            z: root.front === second ? 0 : 1
            onSettled: Qt.callLater(root.prepare)
        }
    }
}
