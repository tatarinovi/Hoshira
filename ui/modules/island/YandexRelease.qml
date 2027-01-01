pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../../design"

ColumnLayout {
    id: panel
    required property var entity
    required property var summary
    required property bool album
    required property bool playlist
    required property bool canPlay
    required property bool busy
    signal openAlbum(var value)
    signal more(string section)
    signal play()
    property string section: "albums"
    property alias list: releases
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        visible: !panel.album && !panel.playlist
        spacing: 4
        Repeater {
            model: [["albums",Tr.t("common.albums")],["singles",Tr.t("yandexRelease.singles")]]
            YandexFilter {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: modelData[1]
                objectName: "artist-" + modelData[0]
                selected: modelData[0] === panel.section
                onClicked: {
                    panel.section = modelData[0];
                    releases.positionViewAtBeginning();
                }
            }
        }
    }
    YandexRows {
        id: releases
        objectName: "artistReleases"
        visible: !panel.album && !panel.playlist
        Layout.fillWidth: true
        Layout.fillHeight: true
        enabled: !panel.busy && !panel.entity.releaseLoading?.[panel.section]
        model: (panel.entity[panel.section] ?? []).map(item => Object.assign({},item,{subtitle:item.year || item.artist}))
        emptyText: panel.busy ? Tr.t("common.loading") : panel.entity.releaseErrors?.[panel.section] || Tr.t("yandexRelease.noReleases")
        more: !!panel.entity.releaseHasMore?.[panel.section]
        onChoose: row => panel.openAlbum(row)
        onLoadMore: panel.more(panel.section)
    }
    ColumnLayout {
        id: card
        objectName: "albumDetails"
        visible: panel.album || panel.playlist
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 4
        readonly property var release: panel.entity.title ? panel.entity : panel.summary
        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true
            YandexArtwork {
                id: cover
                anchors.centerIn: parent
                width: Math.max(0, Math.min(parent.width, parent.height))
                height: width
                picture: card.visible ? card.release.artUrl || panel.summary.artUrl || "" : ""
                resolution: 480
                placeholder: panel.playlist ? "playlist" : "music"
            }
            YandexButton {
                id: playButton
                objectName: "playlistPlay"
                visible: panel.playlist
                enabled: !panel.busy && panel.canPlay
                anchors.centerIn: parent
                symbol: "play"
                text: Tr.t("yandexRelease.enable")
                width: Math.min(48, Math.round(parent.width / 3))
                height: width
                accent: true
                onClicked: panel.play()
                background: HoverFill {
                    radius: Tokens.corner(width / 2)
                    targetColor: playButton.hovered ? Qt.tint(Tokens.accent, Qt.alpha(Tokens.accentInk,0.14)) : Tokens.accent
                    border.width: playButton.visualFocus ? 1 : 0
                    border.color: Tokens.accentInk
                }
            }
        }
        IslandLabel {
            objectName: "albumTitle"
            Layout.fillWidth: true
            visible: panel.album
            text: card.release.title || ""
            font.pixelSize: Tokens.title
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            maximumLineCount: 2
            lineHeight: 1
            elide: Text.ElideRight
        }
        IslandLabel {
            Layout.fillWidth: true
            text: [card.release.artist, card.release.year, card.release.genre].filter(Boolean).join(" · ")
            visible: panel.album && !!text
            color: Tokens.muted
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            lineHeight: 1
        }
    }
}
