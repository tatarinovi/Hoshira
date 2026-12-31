pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../design"

ListView {
    id: list
    property string emptyText: Tr.t("common.empty")
    property bool more: false
    property bool queue: false
    property bool playing: false
    property int playingIndex: -1
    property bool numbered: false
    property bool liked: false
    property bool highlights: false
    property bool compact: false
    property bool episodes: false
    signal choose(var row, int rowIndex)
    signal loadMore()
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    spacing: highlights ? 8 : 0
    function revealCurrent(): void {
        if (queue && visible && playingIndex >= 0 && playingIndex < count)
            positionViewAtIndex(playingIndex, ListView.Contain);
    }
    // Keep the playing row on screen when the mini player takes space.
    // If the listener scrolled elsewhere, preserve that part of the queue.
    property real previousHeight: 0
    onHeightChanged: {
        if (queue && visible && !moving && previousHeight > 0 && height < previousHeight) {
            const row = itemAtIndex(playingIndex);
            if (row && row.y < contentY + previousHeight && row.y + row.height > contentY)
                Qt.callLater(revealCurrent);
        }
        previousHeight = height;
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
        required property int index
        required property var modelData
        readonly property string category: modelData.category || modelData.entityType || ""
        readonly property string titleLabel: modelData.title || modelData.name || Tr.t("common.withoutNames")
        readonly property string subtitle: {
            if (list.numbered) return "";
            const label = modelData.subtitle || modelData.artist || modelData.ownerName ||
                (modelData.artists ?? []).map(a => a.name).join(", ") || modelData.album || "";
            if (!list.highlights) return label;
            if (category === "artist") return [Tr.t("common.artist"), ...(modelData.genres ?? []).slice(0,2)].join(" · ");
            return [category === "album" ? Tr.t("common.album") : Tr.t("common.playlist"), label || modelData.year,
                modelData.trackCount ? Tr.t("common.trackCount") + modelData.trackCount : ""].filter(Boolean).join(" · ");
        }
        readonly property bool current: list.queue && list.playingIndex === Number(modelData.index ?? index)
        readonly property int artSize: list.highlights ? 58 : list.queue ? 44 : list.compact ? 32 : 38
        objectName: "musicRow-" + index
        Accessible.name: titleLabel + " " + subtitle
        hoverEnabled: true
        HoverHandler { enabled: entry.enabled; cursorShape: Qt.PointingHandCursor }
        width: list.width
        height: (list.highlights ? 82 : list.queue ? 58 : list.compact ? 44 : 52) + Math.max(0, Tokens.delta * 2)
        horizontalPadding: list.highlights ? 12 : 9
        enabled: modelData.available !== false
        opacity: enabled ? 1 : 0.5
        onClicked: list.choose(modelData, index)
        background: HoverFill {
            radius: Tokens.radius
            targetColor: entry.hovered || entry.visualFocus ? Tokens.hover
                : entry.current ? Tokens.panelSelection : list.highlights ? Tokens.surface : "transparent"
            Rectangle {
                anchors.bottom: parent.bottom
                x: entry.leftPadding + lineTitle.x
                width: Math.max(0, parent.width - x - entry.horizontalPadding)
                height: 1
                color: Qt.alpha(Tokens.text, 0.12)
                visible: !list.highlights && !entry.current && entry.index < list.count - 1
            }
        }
        contentItem: RowLayout {
            spacing: 10
            IslandLabel {
                Layout.preferredWidth: list.count > 999 ? 34 : list.count > 99 ? 25 : 19
                horizontalAlignment: Text.AlignHCenter
                visible: list.queue || list.numbered
                text: entry.index + 1
                color: entry.current ? Tokens.fgAccent : Tokens.muted
                font.family: Tokens.numberFont
                lineHeight: 1
                wrapMode: Text.NoWrap
            }
            YandexArtwork {
                Layout.preferredWidth: entry.artSize
                Layout.preferredHeight: entry.artSize
                visible: !list.numbered && (entry.category !== "action" || !!entry.modelData.artUrl)
                picture: visible ? entry.modelData.artUrl || "" : ""
                round: entry.category === "artist"
            }
            ColumnLayout {
                id: lineTitle
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2
                IslandLabel {
                    Layout.fillWidth: true
                    text: entry.titleLabel
                    font.pixelSize: list.highlights ? Tokens.subtitle : Tokens.body
                    font.weight: list.numbered ? Font.Medium : Font.DemiBold
                    color: entry.current ? Tokens.fgAccent : Tokens.text
                    lineHeight: 1
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
                IslandLabel {
                    Layout.fillWidth: true
                    text: entry.subtitle
                    visible: !!text
                    font.pixelSize: Tokens.caption
                    color: entry.current ? Tokens.onSelectionSecondary : Tokens.muted
                    lineHeight: 1
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }
            }
            YandexIcon {
                visible: list.liked
                kind: "heart"
                ink: Tokens.accent
                size: 18
            }
            IslandLabel {
                visible: entry.modelData.duration > 0
                text: !visible ? "" : list.episodes ? Math.ceil(entry.modelData.duration / 60) + Tr.t("common.minutes")
                    : Math.floor(entry.modelData.duration / 60) + ":" + String(Math.floor(entry.modelData.duration % 60)).padStart(2, "0")
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.label
                color: entry.current ? Tokens.onSelectionSecondary : Tokens.muted
                lineHeight: 1
                wrapMode: Text.NoWrap
            }
            Loader {
                visible: list.queue
                active: entry.current
                Layout.preferredWidth: 16
                Layout.preferredHeight: 18
                sourceComponent: Row {
                    spacing: 2
                    Repeater {
                        model: [10,16,7,13]
                        Rectangle {
                            id: bar
                            required property int modelData
                            width: 2
                            radius: 1
                            height: modelData
                            color: Tokens.accent
                            anchors.bottom: parent.bottom
                            SequentialAnimation on height {
                                loops: Animation.Infinite
                                running: bar.visible && list.playing && !Tokens.reducedMotion
                                NumberAnimation { to: 4; duration: 150 + bar.modelData * 9; easing.type: Easing.InOutSine }
                                NumberAnimation { to: bar.modelData; duration: 240; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }
            }
        }
    }
    footer: ActionButton {
        text: Tr.t("common.load")
        width: list.width
        height: list.more ? implicitHeight : 0
        visible: list.more
        onClicked: list.loadMore()
    }
}
