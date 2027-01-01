// Adapted from Trendorin/yami 4.0.1 shell/src/scene.rs stage, turntable, karaoke and night.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../../i18n/Tr.js" as Tr
import "../island"

Item {
    id: scene
    property color accent: Tokens.accent
    property color albumAccent: Tokens.accent
    property color albumSecondary: Tokens.secondaryAccent
    readonly property bool customCover: !deck && !city && !!spec.cover
    required property var spec
    required property var player
    required property bool playing
    property bool preview: false
    property bool desktopHover: false
    property bool pauseVisualizer: false
    property string lyric: ""
    property string nextLyric: ""
    property real progress: 0

    readonly property bool city: spec.face === "city"
    readonly property bool karaoke: spec.face === "lyrics"
    readonly property bool deck: spec.face === "turntable"
    readonly property bool wide: !city && !karaoke
    readonly property bool hasTrack: !!player?.trackTitle
    readonly property string title: player?.trackTitle || Tr.t("common.noPlayback")
    readonly property string artist: player?.trackArtist || player?.identity || Tr.t("common.music")
    readonly property string picture: String(player?.trackArtUrl || "")
    readonly property real fraction: Number.isFinite(progress) ? Math.min(1, Math.max(0, progress)) : 0
    readonly property real gap: Math.min(16, width * 0.035)
    readonly property real artScale: deck ? 1.2 : customCover && spec.cover !== "vinyl" ? 1 : 1.4
    readonly property real side: wide ? Math.min(height, width * 0.44 / artScale)
        : city ? Math.min(140, height * 0.4, width * 0.28) : Math.min(44, Math.max(24, height * 0.2))
    readonly property bool compact: height < 130
    readonly property bool showControls: (desktopHover || hover.hovered) && !preview && caption.width >= 155 && hasTrack

    HoverHandler { id: hover }

    component Caption: Text {
        color: Tokens.text
        font.family: Tokens.uiFont
        font.pixelSize: Math.min(Tokens.body, scene.compact ? 13 : 16)
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    Column {
        visible: !scene.hasTrack
        anchors.centerIn: parent
        spacing: 6
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; kind: "music"; size: 30; ink: scene.accent }
        Caption { text: Tr.t("common.noPlayback") }
    }

    Item {
        anchors.fill: parent
        visible: scene.hasTrack
        readonly property bool spectrum: visible && !scene.pauseVisualizer && !Tokens.reducedMotion && (scene.playing || scene.preview)
        id: content
        Loader {
            id: visual
            active: content.spectrum
            x: scene.wide ? caption.x : 0
            width: parent.width - x
            height: scene.city ? parent.height * 0.52 : Math.min(84, parent.height * (scene.karaoke ? 0.30 : 0.25))
            anchors.bottom: parent.bottom
            anchors.bottomMargin: scene.city ? 0 : 7
            opacity: scene.karaoke ? 0.62 : 1
            sourceComponent: AudioVisualizer {
                objectName: "sceneSpectrum"
                accent: scene.accent
                albumAccent: scene.albumAccent
                albumSecondary: scene.albumSecondary
                coverUrl: scene.picture
                spec: scene.city ? Object.assign({}, scene.spec, {visualizer_style:"city"}) : scene.spec
                preview: scene.preview
            }
        }
        Loader {
            id: artwork
            active: content.visible
            x: scene.city ? parent.width - width : 0
            y: scene.wide ? (parent.height - height) / 2 : 0
            width: scene.wide || scene.customCover ? scene.side * scene.artScale : scene.side
            height: scene.side
            sourceComponent: scene.customCover ? styled : scene.deck ? turntable : scene.wide ? sleeve : cover
            Component {
                id: styled
                MusicPlayerCover {
                    picture: scene.picture
                    playing: scene.playing
                    preview: scene.preview
                    cover: scene.spec.cover ?? "sharp"
                    accent: scene.accent
                }
            }
            Component {
                id: turntable
                MusicSceneTurntable {
                    picture: scene.picture
                    preview: scene.preview
                    playing: scene.playing
                    progress: scene.fraction
                }
            }
            Component {
                id: sleeve
                VinylSleeve { accent: scene.accent; picture: scene.picture; playing: scene.playing }
            }
            Component {
                id: cover
                YandexArtwork { picture: scene.picture; round: scene.city; resolution: 256 }
            }
        }
        ActionButton {
            objectName: "sceneCover"
            anchors.fill: artwork
            background: null
            enabled: !scene.preview && !!scene.player?.canTogglePlaying
            Accessible.name: Tr.t("widgetFace.pausePlayback")
            onClicked: scene.player.togglePlaying()
        }
        Caption {
            id: caption
            x: scene.city ? 0 : artwork.width + scene.gap
            width: Math.max(0, parent.width - artwork.width - scene.gap)
            height: scene.karaoke ? artwork.height : scene.compact ? 24 : 32
            rightPadding: scene.showControls ? controls.width + 4 : 0
            text: scene.lyric ? scene.artist + " — " + scene.title : scene.artist
            color: Tokens.muted
        }
        Row {
            id: controls
            anchors.right: caption.right
            anchors.top: parent.top
            spacing: 2
            visible: scene.showControls
            Repeater {
                model: controls.visible ? 3 : 0
                ActionButton {
                    required property int index
                    objectName: "sceneControl-" + index
                    width: scene.compact ? 28 : 32
                    height: width
                    selected: index === 1
                    leadingGlyph: index === 0 ? "previousTrack" : index === 2 ? "nextTrack" : scene.playing ? "pause" : "play"
                    Accessible.name: [Tr.t("widgetFace.previous"), Tr.t("widgetFace.pausePlayback"), Tr.t("widgetFace.next")][index]
                    enabled: !!scene.player && [scene.player.canGoPrevious,scene.player.canTogglePlaying,scene.player.canGoNext][index]
                    onClicked: {
                        if (index === 0) scene.player.previous();
                        else if (index === 1) scene.player.togglePlaying();
                        else scene.player.next();
                    }
                }
            }
        }
        Item {
            id: words
            x: scene.karaoke ? 0 : caption.x
            y: Math.max(caption.height, controls.visible ? controls.height : 0)
            width: scene.karaoke ? parent.width : caption.width
            height: Math.max(0, (scene.city ? parent.height * 0.54 :
                visual.active ? visual.y : parent.height - 6) - y)
            readonly property bool showNext: !scene.city && !!scene.lyric && !!scene.nextLyric && height >= 64
            Caption {
                id: current
                objectName: "sceneLyric"
                width: parent.width
                height: parent.height - (words.showNext ? following.height : 0)
                text: scene.lyric || scene.title
                font.family: Tokens.headingFont
                font.weight: Font.DemiBold
                font.pixelSize: Math.max(12, Math.min(scene.karaoke ? 48 : 32, Math.round(width / 12), Math.floor(height * 0.66)))
                minimumPixelSize: Math.min(15, font.pixelSize)
                fontSizeMode: Text.Fit
                wrapMode: Text.Wrap
                maximumLineCount: scene.city || height < 36 ? 1 : 2
                horizontalAlignment: scene.karaoke ? Text.AlignHCenter : Text.AlignLeft
            }
            Caption {
                id: following
                visible: words.showNext
                anchors.bottom: parent.bottom
                width: parent.width
                height: font.pixelSize + 6
                text: scene.nextLyric
                color: Tokens.muted
                horizontalAlignment: current.horizontalAlignment
            }
        }
        Rectangle {
            visible: !!scene.player?.positionSupported && scene.player.length > 0
            x: scene.wide ? caption.x : 0
            width: parent.width - x
            height: 3
            anchors.bottom: parent.bottom
            radius: height / 2
            color: Qt.alpha(Tokens.muted, 0.25)
            Rectangle {
                width: parent.width * scene.fraction
                height: parent.height
                radius: parent.radius
                color: scene.accent
            }
        }
    }
}
