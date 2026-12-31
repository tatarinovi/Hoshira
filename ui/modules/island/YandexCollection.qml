pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import "../../design"

GridView {
    id: grid
    required property string section
    required property string emptyText
    required property bool more
    signal choose(var row, int rowIndex)
    signal loadMore()
    signal requestUnpin(var row)
    readonly property int columnGap: 10
    readonly property bool playlists: section === "playlists"
    readonly property bool overview: section === "overview"
    readonly property int columns: playlists ? (width >= 600 ? 4 : width >= 445 ? 3 : 2) : width >= 470 ? 2 : 1
    cellWidth: Math.max(1, Math.floor(width / columns))
    cellHeight: playlists ? cellWidth + 46 + Tokens.delta * 2
        : overview ? Math.max(94, Math.floor(height / 2)) : Math.max(72 + Tokens.delta * 2, Math.floor(height / 3))
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    IslandLabel {
        visible: !grid.count
        anchors.centerIn: parent
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: grid.emptyText
        color: Tokens.muted
    }
    delegate: AbstractButton {
        id: tile
        required property int index
        required property var modelData
        readonly property var trailing: modelData.trailing
        readonly property bool canUnpin: grid.section === "pins" && trailing?.op === "unpin" &&
            ["album", "artist", "playlist"].includes(trailing.type) && !!trailing.args?.length
        readonly property string title: modelData.title || modelData.name || Tr.t("common.withoutNames")
        objectName: "musicTile-" + index
        width: grid.cellWidth - grid.columnGap
        height: grid.cellHeight - 8
        enabled: modelData.available !== false
        opacity: enabled ? 1 : 0.5
        hoverEnabled: true
        HoverHandler { enabled: tile.enabled; cursorShape: Qt.PointingHandCursor }
        Accessible.name: title
        onClicked: grid.choose(modelData, index)
        background: HoverFill {
            radius: Tokens.radius
            targetColor: tile.hovered || tile.visualFocus ? Tokens.hover
                : grid.overview || grid.playlists ? "transparent" : Tokens.surface
            border.color: Tokens.accent
            border.width: tile.visualFocus ? 1 : 0
        }
        contentItem: Item {
            Loader {
                active: grid.overview
                anchors.fill: parent
                sourceComponent: WeatherScene {
                    corner: Tokens.radius
                    phase: ["dusk", "dawn", "day", "night"][tile.index % 4]
                    code: [1, 45, 2, 0][tile.index % 4]
                    opacity: tile.hovered ? 0.80 : 1
                    Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
                }
            }
            YandexArtwork {
                id: cover
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: grid.playlists ? 0 : 10
                visible: !grid.overview
                width: grid.playlists ? parent.width : Math.max(0, Math.min(62, parent.height - 20))
                height: width
                resolution: grid.playlists ? 340 : 128
                picture: tile.modelData.artUrl || ""
                round: tile.modelData.entityType === "artist"
                placeholder: grid.playlists ? "playlist" : "music"
                opacity: tile.hovered ? 0.85 : 1
                Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
            }
            Column {
                id: description
                x: grid.overview ? 16 : grid.playlists ? 3 : cover.width + 22
                width: Math.max(0, parent.width - x - (grid.overview ? 12 : grid.playlists ? 4 : 38))
                y: grid.overview ? parent.height - height - 14 : grid.playlists ? cover.height + 7 : (parent.height - height) / 2
                spacing: 3
                IslandLabel {
                    width: parent.width
                    id: tileLabel
                    text: tile.title
                    color: grid.overview ? "white" : Tokens.text
                    font.pixelSize: grid.overview ? Tokens.title : grid.playlists ? Tokens.subtitle : Tokens.body
                    font.weight: Font.DemiBold
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    lineHeight: 1
                    Hint { showing: tile.hovered && tileLabel.truncated; text: tile.title }
                }
                IslandLabel {
                    width: parent.width
                    text: grid.playlists && tile.modelData.count != null ? Tr.t("common.trackCount") + tile.modelData.count : tile.modelData.subtitle || ""
                    visible: !grid.overview && !!text
                    color: Tokens.muted
                    font.pixelSize: Tokens.label
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    lineHeight: 1
                }
            }
            YandexButton {
                objectName: "unpin-" + tile.index
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                visible: grid.section === "pins"
                enabled: tile.canUnpin
                opacity: enabled ? 1 : 0.55
                flat: true
                text: enabled ? Tr.t("common.unpin") : Tr.t("common.pinnedState")
                symbol: "pin"
                contentItem: YandexIcon { kind: "pin"; ink: Tokens.accent; size: 18 }
                onClicked: grid.requestUnpin(tile.modelData)
            }
        }
    }
    footer: ActionButton {
        visible: grid.more
        text: Tr.t("common.load")
        width: grid.width
        height: visible ? implicitHeight : 0
        onClicked: grid.loadMore()
    }
}
