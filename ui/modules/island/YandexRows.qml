pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../design"

ListView {
    id: list
    property string emptyText: "Здесь пока пусто"
    property bool more: false
    property bool queue: false
    property int playingIndex: -1
    signal choose(var row, int rowIndex)
    signal loadMore()
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    spacing: 3
    function revealCurrent(): void {
        if (queue && visible && playingIndex >= 0 && playingIndex < count)
            positionViewAtIndex(playingIndex, ListView.Contain);
    }
    onPlayingIndexChanged: Qt.callLater(revealCurrent)
    onCountChanged: Qt.callLater(revealCurrent)
    onVisibleChanged: if (visible) Qt.callLater(revealCurrent)
    IslandLabel {
        visible: !list.count
        anchors.centerIn: parent
        width: Math.max(0, parent.width - 18)
        horizontalAlignment: Text.AlignHCenter
        text: list.emptyText
        color: Tokens.muted
    }
    delegate: AbstractButton {
        id: entry
        HoverHandler { enabled: entry.enabled; cursorShape: Qt.PointingHandCursor }
        required property int index
        required property var modelData
        readonly property string titleLabel: modelData.title || modelData.name || "Без названия"
        readonly property string subtitle: modelData.subtitle || modelData.artist || (modelData.artists ?? []).map(a => a.name).join(", ") || modelData.album || ""
        readonly property bool current: list.queue && list.playingIndex === Number(modelData.index ?? index)
        objectName: "musicRow-" + index
        Accessible.name: titleLabel + " " + subtitle
        hoverEnabled: true
        width: list.width
        height: 52 + Math.max(0, Tokens.delta * 2)
        enabled: modelData.available !== false
        opacity: enabled ? 1 : 0.5
        onClicked: list.choose(modelData, index)
        background: Rectangle {
            radius: Tokens.radius
            color: entry.current ? Tokens.panelSelection : entry.hovered || entry.visualFocus ? Tokens.hover : list.queue ? "transparent" : Tokens.surface
        }
        contentItem: RowLayout {
            spacing: 9
            Rectangle {
                Layout.leftMargin: 7
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                radius: Tokens.gap
                color: Tokens.hover
                AlbumArt {
                    id: cover
                    anchors.fill: parent
                    sourceSize: Qt.size(96, 96)
                    requestedSource: entry.modelData.artUrl || ""
                    visible: ready
                    property int retries: 0
                    onRequestedSourceChanged: {
                        retries = 0;
                    }
                    Timer {
                        id: retry
                        interval: cover.retries === 0 ? 550 : 1500
                        running: entry.visible && cover.status === Image.Error && cover.retries < 2
                            && /^https?:\/\//i.test(String(cover.requestedSource))
                        onTriggered: {
                            cover.retries++;
                            cover.source = "";
                            cover.source = cover.requestedSource;
                        }
                    }
                }
                YandexIcon {
                    anchors.centerIn: parent
                    visible: !cover.ready
                    kind: "music"
                    ink: Tokens.accent
                    size: 16
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                IslandLabel {
                    Layout.fillWidth: true
                    text: entry.titleLabel
                    color: entry.current ? Tokens.accent : Tokens.text
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
                IslandLabel {
                    Layout.fillWidth: true
                    text: entry.subtitle
                    visible: !!text
                    font.pixelSize: Tokens.caption
                    color: Tokens.muted
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
            }
            IslandLabel {
                Layout.rightMargin: 9
                visible: entry.modelData.duration > 0
                text: visible ? Math.floor(entry.modelData.duration / 60) + ":" + String(Math.floor(entry.modelData.duration % 60)).padStart(2, "0") : ""
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.caption
                color: Tokens.muted
            }
            YandexIcon {
                Layout.rightMargin: 9
                visible: !(entry.modelData.duration > 0)
                kind: "next"
                size: 15
                ink: Tokens.accent
            }
        }
    }
    footer: ActionButton {
        text: "Загрузить ещё"
        width: list.width
        height: list.more ? implicitHeight : 0
        visible: list.more
        onClicked: list.loadMore()
    }
}
