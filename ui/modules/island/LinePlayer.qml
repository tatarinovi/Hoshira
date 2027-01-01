pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import "../../i18n/Tr.js" as Tr
import "../../services/island"
import ".." as Panels

// One transport for the bar and its larger popup. At small widths keep the
// entry point to the popup, then bring back the title and transport as they fit.
Item {
    id: root
    required property IslandMedia media
    property bool active: false
    property bool expanded: false
    signal openRequested()
    readonly property var player: media.player
    readonly property bool available: !!player?.trackTitle
    readonly property string title: player?.trackTitle || player?.identity || Tr.t("common.music")
    readonly property string artist: player?.trackArtist || (available ? player?.identity || "" : "")
    implicitWidth: expanded ? 328 : 216
    implicitHeight: expanded ? 108 + Math.max(0, Tokens.delta * 2) : Tokens.lineHeight
    clip: true

    AbstractButton {
        id: trigger
        objectName: "linePlayerOpen"
        anchors.fill: parent
        anchors.rightMargin: !root.expanded && transport.visible ? transport.width : 0
        enabled: !root.expanded || root.media.yandex.selected
        hoverEnabled: true
        focusPolicy: Qt.StrongFocus
        Accessible.name: [root.title, root.artist].filter(Boolean).join(" · ")
        HoverHandler { enabled: trigger.enabled; cursorShape: Qt.PointingHandCursor }
        Hint { showing: trigger.hovered && !root.expanded; text: trigger.Accessible.name }
        onClicked: root.openRequested()
        background: Panels.PanelState {
            control: trigger
            active: root.active
            restingRadius: 12
            classicFocus: 1
            classicColor: root.active ? Tokens.selected : trigger.hovered ? Tokens.hover : "transparent"
        }
        contentItem: RowLayout {
            spacing: root.expanded ? 16 : 8
            YandexArtwork {
                Layout.leftMargin: root.expanded ? 0 : Math.min(4, trigger.width / 10)
                Layout.preferredWidth: root.expanded ? Math.min(108, trigger.width * .34)
                    : Math.max(0, Math.min(30, trigger.width - 8, root.height - 4))
                Layout.preferredHeight: Layout.preferredWidth
                radius: Tokens.corner(root.expanded ? 16 : 7)
                picture: root.player?.trackArtUrl || ""
                resolution: root.expanded ? 240 : 72
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.bottomMargin: root.expanded ? transport.height + 6 : 0
                visible: root.expanded || trigger.width >= 68
                spacing: root.expanded ? 3 : 0
                IslandLabel {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.title
                    font.family: Tokens.headingFont
                    font.pixelSize: root.expanded ? Tokens.title : Math.min(15, Tokens.label + 1)
                    font.weight: Font.DemiBold
                    color: root.active && Tokens.expressive ? Tokens.primaryContainerInk : Tokens.text
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    lineHeight: 1
                }
                IslandLabel {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    visible: !!text && (root.expanded || root.height >= 32)
                    text: root.artist
                    color: root.active && Tokens.expressive ? Tokens.primaryContainerInk : Tokens.muted
                    font.pixelSize: root.expanded ? Tokens.body : Math.min(13, Tokens.caption)
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    lineHeight: 1
                }
            }
        }
    }
    Row {
        id: transport
        visible: root.available && (root.expanded || root.width >= 160)
        x: root.expanded ? Math.min(108, root.width * .34) + 16 : root.width - width
        y: root.expanded ? root.height - height : Math.round((root.height - height) / 2)
        spacing: root.expanded ? 9 : 0
        Repeater {
            model: ["previousTrack", "toggle", "nextTrack"]
            delegate: YandexButton {
                required property string modelData
                readonly property bool toggle: modelData === "toggle"
                readonly property bool previous: modelData === "previousTrack"
                objectName: "lineMedia_" + modelData
                width: root.expanded ? 40 : 30
                height: root.expanded ? 40 : Math.min(32, root.height)
                flat: true
                accent: root.expanded && toggle
                enabled: toggle ? !!root.player?.canTogglePlaying
                    : previous ? !!root.player?.canGoPrevious : !!root.player?.canGoNext
                symbol: toggle ? root.media.playing ? "pause" : "play" : modelData
                text: toggle ? root.media.playing ? Tr.t("common.pauseAction") : Tr.t("common.play")
                    : previous ? Tr.t("common.previousTrack") : Tr.t("common.nextTrack")
                onClicked: {
                    if (toggle) root.player.togglePlaying();
                    else if (previous) root.player.previous();
                    else root.player.next();
                }
            }
        }
    }
}
