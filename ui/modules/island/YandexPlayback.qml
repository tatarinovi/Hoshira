pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../design"

// Shared transport for the footer and the larger current-track view.
GridLayout {
    id: view
    required property var media
    property bool compact: false
    readonly property bool popupOpen: artistMenu.visible
    readonly property var service: media.yandex
    readonly property var track: service.snapshot
    readonly property bool available: !!track.title
    readonly property bool tiny: compact && width < 440
    // Build a public catalogue URL only, never copy playback or artwork URLs.
    readonly property string shareUrl: {
        if (!available || track.streamActive || track.loading) return "";
        const album = String(track.albumId ?? "");
        const song = String(track.trackId ?? "");
        if (!/^[1-9][0-9]*$/.test(album) || !/^[1-9][0-9]*$/.test(song)) return "";
        return "https://music.yandex.ru/album/" + album + "/track/" + song;
    }
    Timer { id: copied; interval: 1500 }
    property int artSize: 44
    signal showNow()
    signal startWave()
    signal browse(string kind, var value)
    readonly property var performers: {
        const names = (track.artists ?? []).filter(a => a.id && a.name);
        return names.length || !track.artistId ? names : [{id:track.artistId,name:track.artist}];
    }
    onVisibleChanged: if (!visible) artistMenu.close()
    onShareUrlChanged: { copied.stop(); artistMenu.close(); }
    columns: compact ? 5 : 2
    columnSpacing: tiny ? 6 : compact ? 10 : 16
    rowSpacing: 4

    function duration(seconds: real): string {
        const s = Math.floor(Math.max(0, seconds || 0));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    Rectangle {
        visible: !view.tiny
        Layout.minimumWidth: view.artSize
        Layout.minimumHeight: view.artSize
        Layout.rowSpan: view.compact ? 1 : 3
        radius: Tokens.radius
        color: Tokens.sidebar
        MusicWave { objectName: "musicArtFallback"; anchors.fill: parent; visible: !art.ready }
        AlbumArt {
            id: art
            anchors.fill: parent
            visible: ready
            requestedSource: view.track.artUrl || ""
        }
        YandexIcon {
            visible: !art.ready
            anchors.centerIn: parent
            kind: "music"
            size: view.compact ? 18 : 40
        }
        HoverHandler { enabled: view.compact; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: view.compact; onTapped: view.showNow() }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: view.compact ? 165 : 200
        Layout.minimumWidth: 40
        Layout.alignment: Qt.AlignVCenter
        spacing: 3
        IslandLabel {
            Layout.fillWidth: true
            id: song
            objectName: view.compact ? "footerTitle" : "mainTitle"
            readonly property bool link: !view.compact && !!view.track.albumId && !view.track.streamActive && !view.track.loading
            color: titleHover.hovered ? Tokens.accent : Tokens.text
            HoverHandler { id: titleHover; enabled: song.link; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                enabled: song.link
                onTapped: view.browse("album",{id:view.track.albumId,title:view.track.album || view.track.title})
            }
            text: view.track.title || "Яндекс Музыка"
            font.family: Tokens.headingFont
            font.pixelSize: view.compact ? Tokens.label : Tokens.title + 2
            font.weight: Font.DemiBold
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
        IslandLabel {
            Layout.fillWidth: true
            id: singer
            objectName: view.compact ? "footerArtist" : "mainArtist"
            readonly property bool link: !view.compact && view.performers.length > 0 && !view.track.streamActive && !view.track.loading
            HoverHandler { id: artistHover; enabled: singer.link; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                enabled: singer.link
                onTapped: {
                    if (view.performers.length === 1) view.browse("artist",view.performers[0]);
                    else artistMenu.open();
                }
            }
            YandexChoices {
                id: artistMenu
                objectName: "artistMenu"
                options: view.performers
                onChosen: item => view.browse("artist",item)
            }
            text: view.track.artist || (view.track.loading ? "Загрузка…" : !view.available ? "Выберите трек" : "")
            visible: !!text
            color: artistHover.hovered ? Tokens.accent : Tokens.muted
            font.pixelSize: view.compact ? Tokens.caption : Tokens.body
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
        HoverHandler { enabled: view.compact; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: view.compact; onTapped: view.showNow() }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: 140
        visible: !view.tiny && view.available
        spacing: 1
        IslandLabel {
            color: Tokens.muted
            font.family: Tokens.numberFont
            font.pixelSize: Tokens.small
            text: view.duration(seek.pressed ? seek.value : view.media.position)
        }
        LevelSlider {
            HoverHandler { enabled: parent.enabled; cursorShape: Qt.PointingHandCursor }
            id: seek
            objectName: "yandexSeek"
            Layout.fillWidth: true
            Layout.minimumWidth: 40
            implicitWidth: 70
            enabled: view.track.duration > 0 && !view.track.streamActive
            to: Math.max(1, view.track.duration || 0)
            value: Math.min(to, view.media.position)
            live: true
            property bool seeking: false
            Accessible.name: "Позиция в треке"
            onMoved: {
                if (pressed) seeking = true;
                else view.service.send({command:"seek", value:Math.round(value)});
            }
            onPressedChanged: if (!pressed && seeking) {
                seeking = false;
                view.service.send({command:"seek", value:Math.round(value)});
            }
        }
        IslandLabel {
            visible: !view.compact
            color: Tokens.muted
            font.family: Tokens.numberFont
            font.pixelSize: Tokens.small
            text: view.track.duration ? view.duration(view.track.duration) : "—:—"
        }
    }
    RowLayout {
        spacing: view.tiny ? 3 : 6
        Layout.fillWidth: !view.compact
        Layout.alignment: Qt.AlignVCenter
        ActionButton {
            visible: !view.available
            leadingGlyph: "play"
            text: "Моя волна"
            enabled: !view.track.loading
            onClicked: view.startWave()
        }
        Item {
            visible: view.available
            implicitWidth: shareButton.implicitWidth
            implicitHeight: shareButton.implicitHeight
            YandexButton {
                id: shareButton
                objectName: view.compact ? "miniShare" : "mainShare"
                visible: !!view.shareUrl
                symbol: copied.running ? "check" : "share"
                text: copied.running ? "Ссылка скопирована" : "Поделиться · Скопировать ссылку на трек"
                accent: copied.running
                onClicked: {
                    if (!view.shareUrl) return;
                    Quickshell.clipboardText = view.shareUrl;
                    copied.restart();
                }
            }
        }
        Item { visible: view.available && !view.compact; Layout.fillWidth: true }
        YandexButton {
            visible: view.available
            symbol: "previousTrack"
            text: "Предыдущий трек"
            enabled: !!view.media.player?.canGoPrevious
            onClicked: view.media.player.previous()
        }
        YandexButton {
            objectName: view.compact ? "miniToggle" : "mainToggle"
            visible: view.available
            symbol: view.track.playing ? "pause" : "play"
            text: view.track.playing ? "Пауза" : "Воспроизвести"
            accent: true
            enabled: !!view.media.player?.canTogglePlaying
            onClicked: view.media.player.togglePlaying()
        }
        YandexButton {
            visible: view.available
            symbol: "nextTrack"
            text: "Следующий трек"
            enabled: !!view.media.player?.canGoNext
            onClicked: view.media.player.next()
        }
        Item { visible: view.available && !view.compact; Layout.fillWidth: true }
        Item {
            visible: view.available
            implicitWidth: likeButton.implicitWidth
            implicitHeight: likeButton.implicitHeight
            YandexButton {
                id: likeButton
                objectName: view.compact ? "miniLike" : "mainLike"
                visible: view.available && !view.track.streamActive
                symbol: "heart"
                text: view.track.liked ? "Убрать из любимых" : "Мне нравится"
                accent: !!view.track.liked
                onClicked: view.service.send({command:"like"})
            }
        }
    }
    YandexButton {
        visible: view.compact
        text: "Открыть очередь"
        symbol: "queue"
        onClicked: view.showNow()
    }
}
