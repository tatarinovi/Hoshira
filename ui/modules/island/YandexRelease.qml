pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"

ColumnLayout {
    id: panel
    required property var entity
    required property var summary
    required property bool album
    required property bool busy
    signal openAlbum(var value)
    signal more(string section)
    property string section: "albums"
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        visible: !panel.album
        spacing: 5
        Repeater {
            model: [["albums","Альбомы"],["singles","Синглы"]]
            ActionButton {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: 30
                text: modelData[1]
                objectName: "artist-" + modelData[0]
                selected: modelData[0] === panel.section
                onClicked: panel.section = modelData[0]
            }
        }
    }
    YandexRows {
        id: releases
        objectName: "artistReleases"
        visible: !panel.album
        Layout.fillWidth: true
        Layout.fillHeight: true
        enabled: !panel.busy && !panel.entity.releaseLoading?.[panel.section]
        model: (panel.entity[panel.section] ?? []).map(item => Object.assign({},item,{subtitle:item.year || item.artist}))
        emptyText: panel.busy ? "Загрузка…" : panel.entity.releaseErrors?.[panel.section] || "Нет релизов"
        more: !!panel.entity.releaseHasMore?.[panel.section]
        onChoose: row => panel.openAlbum(row)
        onLoadMore: panel.more(panel.section)
    }
    Rectangle {
        id: card
        objectName: "albumDetails"
        visible: panel.album
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Tokens.radius
        color: Tokens.sidebar
        readonly property var release: panel.entity.title ? panel.entity : panel.summary
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4
            Item {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.max(0,Math.min(parent.width,parent.height))
                    height: width
                    radius: Tokens.radius
                    color: Tokens.hover
                    YandexIcon { anchors.centerIn: parent; kind: "music"; ink: Tokens.accent; visible: !cover.ready }
                    AlbumArt {
                        id: cover
                        anchors.fill: parent
                        requestedSource: card.release.artUrl || ""
                        visible: ready
                    }
                }
            }
            IslandLabel {
                objectName: "albumTitle"
                Layout.fillWidth: true
                text: card.release.title || ""
                font.pixelSize: Tokens.subtitle
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            IslandLabel {
                Layout.fillWidth: true
                text: card.release.artist || ""
                visible: !!text
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }
            IslandLabel {
                Layout.fillWidth: true
                text: [card.release.year,card.release.genre,card.release.trackCount ? "Треков: " + card.release.trackCount : ""].filter(Boolean).join(" · ")
                visible: !!text
                color: Tokens.muted
                font.pixelSize: Tokens.caption
                horizontalAlignment: Text.AlignHCenter
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
    }
}
