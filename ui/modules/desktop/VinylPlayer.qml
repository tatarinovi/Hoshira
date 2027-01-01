// Adapted from Trendorin/yami v4.0.1 shell/src/player.rs card.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../i18n/Tr.js" as Tr
import "../../design"

Item {
    id: card
    property color accent: Tokens.accent
    required property var player
    required property bool playing
    readonly property bool vertical: height > 205 && height > width * 0.85
    readonly property real side: Math.max(0, Math.floor(vertical
        ? Math.min(width / 1.4, height - 104)
        : Math.min(height, width * 0.4, (width - 112) / 1.4)))
    objectName: "vinylPlayer"
    VinylSleeve {
        id: sleeve
        accent: card.accent
        width: card.side * 1.4
        height: card.side
        x: card.vertical ? (card.width - width) / 2 : 0
        y: card.vertical ? (card.height - height - 96) / 2 : (card.height - height) / 2
        picture: card.player?.trackArtUrl || ""
        playing: !!card.player && card.playing
        ActionButton {
            objectName: "vinylCoverButton"
            anchors.left: parent.left
            width: card.side
            height: width
            background: null
            enabled: !!card.player?.canTogglePlaying
            Accessible.name: Tr.t("widgetFace.pausePlayback")
            onClicked: card.player.togglePlaying()
        }
    }
    Column {
        x: card.vertical ? 0 : sleeve.width + 10
        y: card.vertical ? sleeve.y + sleeve.height + 10 : (card.height - height) / 2
        width: card.width - x
        spacing: 4
        Text {
            objectName: "vinylTitle"
            width: parent.width
            font.family: Tokens.headingFont
            font.weight: Font.DemiBold
            font.pixelSize: Math.min(Tokens.title, 19)
            color: Tokens.text
            textFormat: Text.PlainText
            elide: Text.ElideRight
            horizontalAlignment: card.vertical ? Text.AlignHCenter : Text.AlignLeft
            text: card.player?.trackTitle || Tr.t("common.noPlayback")
        }
        Text {
            width: parent.width
            font.family: Tokens.uiFont
            font.pixelSize: Math.min(Tokens.body, 15)
            color: Tokens.muted
            textFormat: Text.PlainText
            elide: Text.ElideRight
            horizontalAlignment: card.vertical ? Text.AlignHCenter : Text.AlignLeft
            text: card.player?.trackArtist || Tr.t("common.music")
        }
        Row {
            spacing: 3
            x: card.vertical ? (parent.width - width) / 2 : 0
            Repeater {
                model: card.player ? 3 : 0
                ActionButton {
                    required property int index
                    objectName: "vinylControl-" + index
                    width: Math.min(38, Math.floor((parent.parent.width - 6) / 3))
                    height: width
                    selected: index === 1
                    leadingGlyph: index === 0 ? "previousTrack" : index === 2 ? "nextTrack" : card.playing ? "pause" : "play"
                    Accessible.name: [Tr.t("widgetFace.previous"), Tr.t("widgetFace.pausePlayback"), Tr.t("widgetFace.next")][index]
                    enabled: !!card.player && [card.player.canGoPrevious,card.player.canTogglePlaying,card.player.canGoNext][index]
                    onClicked: {
                        if (index === 0) card.player.previous();
                        else if (index === 1) card.player.togglePlaying();
                        else card.player.next();
                    }
                }
            }
        }
    }
}
