// Adapted from Trendorin/yami 4.0.1 shell/src/player.rs card, poster and strip.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../../i18n/Tr.js" as Tr

Item {
    id: music
    required property var spec
    required property var player
    required property bool playing
    property color accent: Tokens.accent
    property real progress: 0
    property bool desktopHover: false
    property bool pauseVisualizer: false
    property bool preview: false
    readonly property bool poster: spec.face === "poster"
    readonly property bool strip: spec.face === "strip"
    readonly property string treatment: spec.cover || "sharp"
    readonly property real ratio: treatment === "vinyl" ? 1.4 : 1
    readonly property real gap: Math.max(4, Math.min(width * 0.035, 16))
    readonly property bool compact: width < 265 || height < 104
    readonly property bool inlineControls: poster || strip
    readonly property bool hasTrack: !!player?.trackTitle
    readonly property bool showControls: hasTrack && (!poster || desktopHover || hover.hovered)
    readonly property real barSpace: strip && width >= 390 ? width * 0.18 : 0
    readonly property real footer: Math.min(height * 0.48, compact ? 54 : 76)
    readonly property real side: poster ? Math.min(width / ratio, height - footer)
        : Math.min(height, width * (strip ? 0.25 : 0.40) / ratio)

    HoverHandler { id: hover }
    MusicPlayerCover {
        id: artwork
        objectName: "playerCover"
        width: music.side * music.ratio
        height: music.side
        x: music.poster ? (parent.width - width) / 2 : 0
        y: (parent.height - height - (music.poster ? music.footer : 0)) / 2
        cover: music.treatment
        playing: music.hasTrack && music.playing
        picture: String(music.player?.trackArtUrl || "")
        preview: music.preview
        accent: music.accent
    }
    Item {
        id: details
        x: music.poster ? 0 : artwork.width + music.gap
        y: music.poster ? parent.height - music.footer : 0
        width: Math.max(0, parent.width - x)
        height: parent.height - y
        readonly property int buttonSize: Math.min(music.compact ? 26 : 34, Math.floor(height / (music.inlineControls ? 1.3 : 2.4)))
        readonly property bool single: width < buttonSize * 3 + (music.inlineControls ? 84 : 4)
        readonly property real contentHeight: height - (timeline.visible ? 7 : 0)
        Column {
            id: metadata
            width: Math.max(0, parent.width - music.barSpace
                - (controls.visible && music.inlineControls ? controls.width + music.gap : 0))
            y: Math.max(0, (details.contentHeight - height
                - (!music.inlineControls && controls.visible ? controls.height + 4 : 0)) / 2)
            spacing: 2
            Text {
                objectName: "playerTitle"
                text: music.player?.trackTitle || Tr.t("common.noPlayback")
                font.family: Tokens.headingFont
                font.weight: Font.DemiBold
                font.pixelSize: Math.min(music.compact ? 15 : 21, Math.max(10, Math.floor(details.height * (music.inlineControls ? 0.32 : 0.21))))
                color: Tokens.text
                width: parent.width
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
            Text {
                text: music.player?.trackArtist || music.player?.identity || Tr.t("common.music")
                font.family: Tokens.uiFont
                font.pixelSize: music.compact ? 12 : 14
                color: Tokens.muted
                visible: details.contentHeight >= (music.inlineControls ? 35 : 63)
                width: parent.width
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
        }
        Row {
            id: controls
            visible: music.showControls
            spacing: 2
            x: music.inlineControls ? parent.width - width : 0
            y: music.inlineControls ? (details.contentHeight - height) / 2 : metadata.y + metadata.height + 4
            Repeater {
                model: details.single ? [1] : [0,1,2]
                ActionButton {
                    required property int modelData
                    objectName: "playerControl-" + modelData
                    width: details.buttonSize
                    height: width
                    selected: modelData === 1
                    leadingGlyph: modelData === 0 ? "previousTrack" : modelData === 2 ? "nextTrack" : music.playing ? "pause" : "play"
                    Accessible.name: [Tr.t("widgetFace.previous"), Tr.t("widgetFace.pausePlayback"), Tr.t("widgetFace.next")][modelData]
                    enabled: !!music.player && [music.player.canGoPrevious, music.player.canTogglePlaying, music.player.canGoNext][modelData]
                    onClicked: {
                        if (modelData === 0) music.player.previous();
                        else if (modelData === 1) music.player.togglePlaying();
                        else music.player.next();
                    }
                }
            }
        }
        Rectangle {
            id: timeline
            visible: !!music.player?.positionSupported && music.player.length > 0
            width: parent.width
            anchors.bottom: parent.bottom
            height: 3
            radius: 1.5
            color: Qt.alpha(music.accent, 0.22)
            Rectangle {
                width: parent.width * (Number.isFinite(music.progress) ? Math.max(0, Math.min(1, music.progress)) : 0)
                height: parent.height
                color: music.accent
                radius: parent.radius
            }
        }
    }
    Loader {
        id: spectrum
        active: visible && width >= 32 && music.hasTrack && (music.preview || music.playing)
            && !music.pauseVisualizer && !Tokens.reducedMotion && (!music.poster || music.treatment !== "disc")
        width: music.poster ? artwork.height : music.strip ? Math.max(0, music.barSpace - music.gap)
            : Math.max(0, details.width - controls.width - music.gap)
        height: music.poster ? artwork.height * 0.24 : details.buttonSize
        x: music.poster ? artwork.x : music.strip ? details.x + metadata.width : parent.width - width
        y: music.poster ? artwork.y + artwork.height - height : details.y + controls.y
        sourceComponent: Item {
            Rectangle {
                visible: music.poster
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: "#99000000" }
                }
            }
            AudioVisualizer {
                anchors.fill: parent
                accent: music.accent
                spec: music.spec
                coverUrl: String(music.player?.trackArtUrl || "")
                preview: music.preview
            }
        }
    }
}
