pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../../design"

// Shared transport for the footer and the larger current-track view.
GridLayout {
    id: view
    required property var service
    property bool compact: false
    readonly property bool popupOpen: artistMenu.visible
    readonly property var track: service.snapshot
    readonly property bool available: !!track.title
    readonly property bool tiny: compact && width < 520
    function dismissPopup(): void { artistMenu.close(); }
    signal showNow()
    signal startWave()
    signal browse(string kind, var value)
    readonly property var performers: {
        const names = (track.artists ?? []).filter(a => a.id && a.name);
        return names.length || !track.artistId ? names : [{id:track.artistId,name:track.artist}];
    }
    onVisibleChanged: if (!visible) artistMenu.close()
    columns: compact ? 4 : 1
    columnSpacing: tiny ? 6 : 12
    rowSpacing: 5

    function duration(seconds: real): string {
        const s = Math.floor(Math.max(0, seconds || 0));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    YandexArtwork {
        id: art
        objectName: view.compact ? "footerCover" : "mainCover"
        visible: !view.tiny
        Layout.row: 0
        Layout.column: 0
        Layout.fillWidth: !view.compact
        Layout.fillHeight: !view.compact
        Layout.preferredWidth: 40
        Layout.preferredHeight: view.compact ? 40 : 180
        Layout.minimumHeight: view.compact ? 40 : 0
        picture: view.track.artUrl || ""
        resolution: view.compact ? 96 : 512
        placeholder: ""
        radius: view.compact ? Math.min(8, Tokens.radius) : Math.min(10, Tokens.radius)
        MusicWave {
            objectName: view.compact ? "footerArtFallback" : "musicArtFallback"
            anchors.fill: parent
            visible: !art.ready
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
        Layout.row: view.compact ? 0 : 1
        Layout.column: view.compact ? 1 : 0
        Layout.fillWidth: true
        Layout.preferredWidth: view.compact ? 168 : 200
        Layout.minimumWidth: 40
        Layout.alignment: Qt.AlignVCenter
        spacing: 1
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
            text: view.track.title || Tr.t("common.yandexMusic")
            lineHeight: 1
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
                objectName: view.compact ? "footerArtistMenu" : "artistMenu"
                options: view.performers
                onChosen: item => view.browse("artist",item)
            }
            text: view.track.artist || (view.track.loading ? Tr.t("common.loading") : !view.available ? Tr.t("common.selectTrack") : "")
            lineHeight: 1
            visible: !!text
            color: artistHover.hovered ? Tokens.accent : Tokens.muted
            font.pixelSize: view.compact ? Tokens.caption : Tokens.body
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
        HoverHandler { enabled: view.compact; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: view.compact; onTapped: view.showNow() }
    }
    Item {
        Layout.row: view.compact ? 0 : 2
        Layout.column: view.compact ? 3 : 0
        Layout.fillWidth: true
        Layout.preferredWidth: 188
        Layout.minimumWidth: view.compact ? 130 : 80
        implicitHeight: view.compact ? 28 : 31 + Math.max(Tokens.delta, 0)
        visible: !view.tiny && view.available
        IslandLabel {
            id: positionLabel
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            height: view.compact ? parent.height : implicitHeight
            verticalAlignment: Text.AlignVCenter
            lineHeight: 1
            color: Tokens.muted
            font.family: Tokens.numberFont
            font.features: { "tnum": 1 }
            font.pixelSize: Tokens.small
            text: view.duration(seek.pressed ? seek.value : view.service.player.position)
        }
        LevelSlider {
            HoverHandler { enabled: parent.enabled; cursorShape: Qt.PointingHandCursor }
            id: seek
            objectName: view.compact ? "footerSeek" : "yandexSeek"
            anchors.left: view.compact ? positionLabel.right : parent.left
            anchors.right: view.compact ? lengthLabel.left : parent.right
            anchors.leftMargin: view.compact ? 8 : 0
            anchors.rightMargin: seek.anchors.leftMargin
            height: view.compact ? parent.height : 18
            horizontalPadding: 0
            handle: Rectangle {
                x: seek.visualPosition * (seek.availableWidth - width)
                y: (seek.height - height) / 2
                implicitWidth: seek.pressed || seek.hovered ? 13 : 10
                implicitHeight: implicitWidth
                radius: width / 2
                color: seek.visualFocus || seek.hovered ? Tokens.accent : Tokens.text
                Behavior on implicitWidth { NumberAnimation { duration: Tokens.fade } }
            }
            enabled: view.track.duration > 0 && !view.track.streamActive
            to: Math.max(1, view.track.duration || 0)
            value: Math.min(to, view.service.player.position)
            live: true
            property bool seeking: false
            Accessible.name: Tr.t("common.trackPosition")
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
            id: lengthLabel
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: view.compact ? parent.height : implicitHeight
            verticalAlignment: Text.AlignVCenter
            lineHeight: 1
            color: Tokens.muted
            font.family: Tokens.numberFont
            font.features: { "tnum": 1 }
            font.pixelSize: Tokens.small
            text: view.track.duration ? view.duration(view.track.duration) : "—:—"
        }
    }
    RowLayout {
        Layout.row: view.compact ? 0 : 3
        Layout.column: view.compact ? 2 : 0
        spacing: view.tiny ? 3 : view.compact ? 6 : view.width < 230 ? 4 : 10
        Layout.minimumWidth: view.compact ? implicitWidth : 190
        Layout.fillWidth: !view.compact
        Layout.alignment: Qt.AlignVCenter
        ActionButton {
            visible: !view.available
            leadingGlyph: "play"
            text: Tr.t("common.myWave")
            enabled: !view.track.loading
            onClicked: view.startWave()
        }
        Item {
            visible: view.available
            implicitWidth: shareButton.implicitWidth
            implicitHeight: shareButton.implicitHeight
            YandexShare {
                id: shareButton
                flat: true
                objectName: view.compact ? "miniShare" : "mainShare"
                track: view.track
                onShareUrlChanged: artistMenu.close()
            }
        }
        Item { visible: view.available && !view.compact; Layout.fillWidth: true }
        YandexButton {
            visible: view.available
            symbol: "previousTrack"
            flat: true
            text: Tr.t("common.previousTrack")
            enabled: !!view.service.player?.canGoPrevious
            onClicked: view.service.player.previous()
        }
        YandexButton {
            id: toggle
            implicitWidth: view.compact ? 32 : 38
            implicitHeight: implicitWidth
            objectName: view.compact ? "miniToggle" : "mainToggle"
            visible: view.available
            symbol: view.track.playing ? "pause" : "play"
            text: view.track.playing ? Tr.t("common.pause") : Tr.t("common.play")
            accent: true
            background: HoverFill {
                radius: Tokens.corner(width / 2)
                targetColor: toggle.hovered ? Qt.tint(Tokens.accent, Qt.alpha(Tokens.accentInk, 0.12)) : Tokens.accent
                border.width: toggle.visualFocus ? 1 : 0
                border.color: Tokens.text
            }
            enabled: !!view.service.player?.canTogglePlaying
            onClicked: view.service.player.togglePlaying()
        }
        YandexButton {
            visible: view.available
            symbol: "nextTrack"
            flat: true
            text: Tr.t("common.nextTrack")
            enabled: !!view.service.player?.canGoNext
            onClicked: view.service.player.next()
        }
        Item { visible: view.available && !view.compact; Layout.fillWidth: true }
        Item {
            visible: view.available
            implicitWidth: likeButton.implicitWidth
            implicitHeight: likeButton.implicitHeight
            YandexButton {
                id: likeButton
                flat: true
                objectName: view.compact ? "miniLike" : "mainLike"
                visible: view.available && !view.track.streamActive
                symbol: "heart"
                text: view.track.liked ? Tr.t("common.removeFavorite") : Tr.t("common.liked")
                accent: !!view.track.liked
                onClicked: view.service.send({command:"like"})
            }
        }
    }
}
