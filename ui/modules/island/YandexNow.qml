pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../services/island/TimedLines.js" as Timed

RowLayout {
    id: view

    required property var service
    required property bool narrow
    required property bool lyrics
    required property var lines
    required property string lyricMessage
    required property bool timed
    readonly property var stateData: service.snapshot
    readonly property bool popupOpen: playback.popupOpen
    signal startWave()
    signal setLyrics(bool show)
    signal browse(string kind, var value)
    function dismissPopup(): void { playback.dismissPopup(); }
    spacing: 18

    ColumnLayout {
        id: playerColumn
        visible: !view.narrow
        Layout.fillWidth: false
        Layout.fillHeight: true
        Layout.preferredWidth: Math.max(190, Math.round(view.width / 3))
        Layout.leftMargin: Math.round(view.width * 0.03)
        Layout.rightMargin: Layout.leftMargin
        spacing: 8
        IslandLabel {
            objectName: "musicSource"
            Layout.fillWidth: true
            Layout.preferredHeight: queueTabs.height
            visible: !!text
            text: view.service.sourceLabel || ""
            color: Tokens.accent
            font.pixelSize: Tokens.body
            font.weight: Font.DemiBold
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        YandexPlayback {
            id: playback
            Layout.fillWidth: true
            Layout.fillHeight: true
            service: view.service
            onStartWave: view.startWave()
            onBrowse: (kind, value) => view.browse(kind, value)
        }
    }
    Rectangle {
        visible: playerColumn.visible
        Layout.fillHeight: true
        implicitWidth: 1
        color: Qt.alpha(Tokens.text, 0.09)
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 12
        Item {
            id: queueTabs
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(190 + 6 * Tokens.delta, parent.width)
            implicitHeight: 32
            Rectangle {
                objectName: "queueTabIndicator"
                z: 1
                property real offset: view.lyrics ? 0.75 : 0.25
                anchors.bottom: parent.bottom
                x: queueTabs.width * offset - width / 2
                width: Math.max(0, queueTabs.width / 2 - 28)
                height: 2
                radius: 1
                color: Tokens.accent
                Behavior on offset { NumberAnimation { duration: Tokens.musicReveal; easing.type: Easing.InOutCubic } }
            }
            Row {
                anchors.fill: parent
                Repeater {
                    model: [Tr.t("common.queue"), Tr.t("common.text")]
                    ActionButton {
                        id: tab
                        required property string modelData
                        required property int index
                        objectName: index ? "lyricsButton" : "musicQueueButton"
                        width: queueTabs.width / 2
                        height: queueTabs.height
                        text: modelData
                        selected: (index === 1) === view.lyrics
                        onClicked: view.setLyrics(index === 1)
                        background: HoverFill {
                            radius: Tokens.corner(Tokens.gap)
                            targetColor: tab.hovered || tab.visualFocus ? Tokens.hover : "transparent"
                        }
                        contentItem: IslandLabel {
                            text: tab.text
                            font.pixelSize: Tokens.body
                            font.weight: tab.selected ? Font.DemiBold : Font.Medium
                            color: tab.selected ? Tokens.accent : Tokens.muted
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            lineHeight: 1
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            Behavior on color { ColorAnimation { duration: Tokens.fade } }
                        }
                    }
                }
            }
        }
        YandexRows {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !view.lyrics
            queue: true
            playing: !!view.stateData.playing
            objectName: "yandexQueue"
            model: view.stateData.queueTracks ?? []
            emptyText: view.stateData.loading ? Tr.t("common.loading") : Tr.t("yandexNow.selectTrack")
            playingIndex: Number(view.stateData.queueIndex || 0) - 1
            onChoose: (row, index) => view.service.send({command:"play_queue",index:row.index ?? index})
        }
        ListView {
            id: lyricList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: synced ? 14 : 9
            topMargin: synced ? height / 2 : 0
            bottomMargin: topMargin
            boundsBehavior: Flickable.StopAtBounds
            visible: view.lyrics
            model: view.lines
            objectName: "musicLyrics"
            readonly property bool synced: visible && view.timed && count > 0
            property real position: 0
            property double sampledAt: 0
            property real sampledPosition: 0
            function updateClock(): void {
                if (!synced) return;
                const now = Date.now();
                const observed = Number(view.stateData.positionObservedAt) * 1000;
                sampledAt = observed > 0 ? Math.min(observed, now) : now;
                sampledPosition = Number(view.stateData.position) || 0;
                tick();
            }
            function tick(): void {
                const elapsed = Math.min(2.5, Math.max(0, (Date.now() - sampledAt) / 1000));
                position = sampledPosition + (clock.running ? elapsed : 0);
            }
            onSyncedChanged: updateClock()
            Connections {
                target: view
                function onStateDataChanged(): void { lyricList.updateClock(); }
            }
            Timer {
                id: clock
                running: lyricList.synced && !!view.stateData.playing && !view.stateData.stopped
                repeat: true
                interval: 65
                onTriggered: lyricList.tick()
                onRunningChanged: lyricList.updateClock()
            }
            readonly property var stamps: synced ? Timed.timeline(view.lines) : []
            currentIndex: stamps[Timed.indexAt(stamps, position)]?.row ?? -1
            function follow(): void {
                if (!synced || moving || !currentItem) return;
                const y = currentItem.y + (currentItem.height - height) / 2;
                scroll.stop();
                scroll.to = Math.max(originY - topMargin, Math.min(originY + contentHeight + bottomMargin - height, y));
                scroll.start();
            }
            NumberAnimation {
                id: scroll
                target: lyricList
                property: "contentY"
                duration: Tokens.lyricsMotion
                easing.type: Easing.InOutCubic
            }
            onCurrentIndexChanged: {
                scroll.stop();
                if (currentIndex >= 0) Qt.callLater(follow);
            }
            onCurrentItemChanged: if (currentItem) Qt.callLater(follow)
            onHeightChanged: if (synced) Qt.callLater(follow)
            onMovementStarted: scroll.stop()
            IslandLabel {
                anchors.centerIn: parent
                visible: !lyricList.count
                objectName: "musicLyricMessage"
                text: view.lyricMessage
                color: Tokens.muted
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
            }
            delegate: Item {
                id: line
                required property var modelData
                required property int index
                readonly property int distance: lyricList.currentIndex < 0 ? -1 : Math.abs(index - lyricList.currentIndex)
                // Reserve the largest size so a change of focus never reflows a verse.
                readonly property real peak: lyricList.synced ? 1.42 : 1
                width: lyricList.width
                height: Math.max(lyricList.synced ? 36 : 20, Math.ceil(verse.implicitHeight * peak))
                IslandLabel {
                    id: verse
                    anchors.centerIn: parent
                    width: (line.width - 10) / line.peak
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: lyricList.synced ? Tokens.title : Tokens.subtitle
                    font.weight: Font.DemiBold
                    lineHeight: 1.08
                    scale: line.distance === 0 ? line.peak : line.distance === 1 ? 1.13 : 1
                    text: line.modelData.text || ""
                    color: line.distance === 0 ? Tokens.accent : Tokens.text
                    opacity: line.distance < 1 ? 1 : line.distance === 1 ? 0.81 : 0.55
                    Behavior on scale {
                        NumberAnimation { duration: Tokens.lyricsZoom; easing.type: Easing.InOutCubic }
                    }
                    Behavior on color { ColorAnimation { duration: Tokens.fade } }
                    Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
                }
                HoverHandler { enabled: seekLine.enabled; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    id: seekLine
                    enabled: lyricList.synced && typeof line.modelData.time === "number" && line.modelData.time >= 0
                    onTapped: view.service.send({command:"seek", value:Math.round(line.modelData.time)})
                }
            }
        }
    }
}
