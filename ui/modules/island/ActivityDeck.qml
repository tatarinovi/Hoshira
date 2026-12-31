pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import "../../design"

Item {
    id: deck
    objectName: "activityDeck"
    required property LiveActivities live
    property bool reducedMotion: Tokens.reducedMotion
    signal activate(string key)
    implicitHeight: 72

    readonly property int count: live.keys.length
    readonly property int columns: count > 1 && width >= 560 ? 2 : 1
    readonly property int lastIndex: Math.max(0, count - columns)
    property int firstIndex: 0
    onLastIndexChanged: firstIndex = Math.min(firstIndex, lastIndex)
    property real position: firstIndex
    readonly property bool moving: position !== firstIndex
    Behavior on position {
        enabled: !deck.reducedMotion && deck.lastIndex > 0
        NumberAnimation { duration: Tokens.islandResize; easing.type: Easing.OutCubic }
    }

    // An integer model keeps delegates and their press state alive on progress updates.
    Item {
        id: strip
        anchors.fill: parent
        anchors.leftMargin: deck.lastIndex ? 36 : 0
        anchors.rightMargin: anchors.leftMargin
        clip: true
        readonly property real stride: (width + 12) / deck.columns
        Repeater {
            model: deck.count
            Loader {
                id: slot
                required property int index
                x: (index - Math.min(deck.position, deck.lastIndex)) * strip.stride
                width: Math.max(0, strip.stride - 12)
                height: strip.height
                active: width > 0 && x > -width && x < strip.width
                enabled: !deck.moving
                sourceComponent: ActivityTile {
                    live: deck.live
                    activityKey: deck.live.keys[slot.index] ?? ""
                    reducedMotion: deck.reducedMotion
                    onActivate: key => deck.activate(key)
                }
            }
        }
    }

    Repeater {
        model: deck.lastIndex ? 2 : 0
        AbstractButton {
            id: nav
            required property int index
            readonly property bool forward: index === 1
            objectName: forward ? "activityNext" : "activityPrevious"
            Accessible.name: forward ? Tr.t("activityDeck.next") : Tr.t("activityDeck.previous")
            x: forward ? deck.width - width : 0
            anchors.verticalCenter: deck.verticalCenter
            width: 30
            height: 36
            enabled: forward ? deck.firstIndex < deck.lastIndex : deck.firstIndex > 0
            opacity: enabled ? 1 : 0.35
            hoverEnabled: true
            HoverHandler { cursorShape: Qt.PointingHandCursor; enabled: nav.enabled }
            onClicked: deck.firstIndex += forward ? 1 : -1
            background: HoverFill {
                radius: Tokens.radius
                targetColor: nav.hovered || nav.visualFocus ? Tokens.hover : "transparent"
                Glyph {
                    anchors.centerIn: parent
                    kind: nav.forward ? "next" : "back"
                    size: 17
                }
            }
        }
    }

    // Receive vertical wheels and horizontal touchpad gestures even above buttons.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        enabled: deck.lastIndex > 0
        property real distance: 0
        property int direction: 0
        Timer { id: gesture; interval: 170 }
        onWheel: event => {
            const angle = event.angleDelta.y || event.angleDelta.x;
            const pixels = event.pixelDelta.y || event.pixelDelta.x;
            if (!angle && !pixels) {
                event.accepted = false;
                return;
            }
            event.accepted = true;
            // Wayland can supply both deltas for one wheel detent.
            const delta = Math.abs(angle) >= 120 || !pixels ? angle / 120 : pixels / 36;
            const first = !gesture.running || direction * delta < 0;
            if (first) distance = 0;
            distance += delta;
            if (first || Math.abs(distance) >= 1) {
                direction = Math.sign(delta);
                deck.firstIndex = Math.max(0, Math.min(deck.lastIndex, deck.firstIndex - direction));
                distance = 0;
            }
            gesture.restart();
        }
    }
}
