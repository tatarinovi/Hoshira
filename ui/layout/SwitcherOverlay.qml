pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import "../modules"
import "../design"

GlassWindow {
    id: overlay
    required property WindowSwitcher controller
    readonly property int count: controller.entries.length
    readonly property int availableWidth: Math.floor((controller.monitor?.width ?? 1920) * 0.9 - 96)
    readonly property int thumbnailScale: controller.link.preferences.switcher?.thumbnail_scale ?? 100
    readonly property int span: Math.round(Math.min(316, Math.floor(availableWidth / 5)) * thumbnailScale / 100)
    readonly property int slotsShown: Math.min(count, span * 5 <= availableWidth ? 5 : 3)
    readonly property int cardHeight: Math.round(span * 0.58) + 58
    readonly property int first: Math.max(0, Math.min(count - slotsShown, controller.index - Math.floor(slotsShown / 2)))
    readonly property bool overflow: count > slotsShown
    screen: controller.monitor
    requestedVisible: controller.revealed
    normalNamespace: "hoshira-switcher"
    liquidRegion: Region {
        width: Math.round(overlay.width)
        height: Math.round(overlay.height)
        radius: Tokens.radius * 2
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    implicitWidth: Math.max(1, slotsShown * span + (overflow ? 96 : 32))
    implicitHeight: cardHeight + (overflow ? 78 : 44)
    Rectangle {
        anchors.fill: parent
        radius: Tokens.radius * 2
        color: Tokens.liquidGlass ? "transparent" : Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.panel, 0.95)
        Item {
            id: strip
            anchors.fill: parent
            anchors.topMargin: 22
            anchors.bottomMargin: overlay.overflow ? 56 : 22
            clip: true
            property real offset: overlay.first
            Behavior on offset {
                enabled: overlay.controller.revealed && !Tokens.reducedMotion
                NumberAnimation { duration: Tokens.fade; easing.type: Easing.OutCubic }
            }
            Repeater {
                model: overlay.controller.revealed ? overlay.count : 0
                Loader {
                    id: slot
                    required property int index
                    readonly property real location: index - strip.offset
                    x: (strip.width - overlay.span * overlay.slotsShown) / 2 + location * overlay.span + 7
                    width: overlay.span - 14
                    height: strip.height
                    active: x < strip.width && x + width > 0
                    opacity: Math.max(0.35, Math.min(1, 1 + location, overlay.slotsShown - location))
                    sourceComponent: SwitcherCard {
                        entry: overlay.controller.entries[slot.index] ?? ({})
                        previewId: (overlay.controller.link.umbriel ? entry.native_id : entry.id) ?? ""
                        selected: slot.index === overlay.controller.index
                        distance: Math.abs(slot.index - overlay.controller.index)
                        inStrip: overlay.controller.revealed && slot.index >= overlay.first && slot.index < overlay.first + overlay.slotsShown
                        privateMode: overlay.controller.link.privateOn(overlay.controller.output)
                        lib: overlay.controller.lib
                        onChoose: overlay.controller.finish(entry.id)
                    }
                }
            }
            WheelHandler {
                target: null
                onWheel: event => {
                    const d = event.angleDelta.y || event.angleDelta.x;
                    if (d) overlay.controller.step(d > 0 ? -1 : 1);
                }
            }
        }
        Row {
            visible: overlay.overflow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            spacing: 14
            Glyph {
                kind: "back"; size: 24
                TapHandler { onTapped: overlay.controller.step(-1) }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (overlay.controller.index + 1) + " / " + overlay.count
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.body
                color: Tokens.text
            }
            Glyph {
                kind: "next"; size: 24
                TapHandler { onTapped: overlay.controller.step(1) }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
    }
}
