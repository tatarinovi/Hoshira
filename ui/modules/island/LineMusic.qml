pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../i18n/Tr.js" as Tr
import "../../services/island"

Item {
    id: root
    required property IslandMedia media
    signal yandexRequested()
    signal dismiss()
    readonly property var player: media.player
    readonly property var service: media.yandex
    readonly property var snapshot: service.snapshot
    readonly property bool signedIn: service.connected && !!snapshot.authenticated
    readonly property bool showQueue: signedIn && service.selected
    readonly property real duration: player?.lengthSupported !== false && isFinite(player?.length)
        ? Math.max(0, player.length) : 0
    implicitWidth: 360
    implicitHeight: (cover.available ? 420 : 214) + Math.max(0, Tokens.delta * 5)

    function openYandex(): void {
        media.pinned = media.activeExternal ? service.player : null;
        yandexRequested();
    }
    function timestamp(seconds: real): string {
        if (!isFinite(seconds) || seconds < 0) return "—:—";
        return Math.floor(seconds / 60) + ":" + String(Math.floor(seconds % 60)).padStart(2, "0");
    }

    // Compact status snapshots can omit the queue. Fetch details only on
    // entry or a changed track and retain just the upcoming row in this view.
    readonly property string queueKey: visible && showQueue
        ? String(snapshot.trackId || snapshot.title || "idle") : ""
    property var upcoming: null
    function updateQueue(): void {
        upcoming = null;
        if (!queueKey) return;
        if (snapshot.queueTracks) readQueue(snapshot);
        else if (!service.viewOpen) service.send({command:"details"});
    }
    function readQueue(reply: var): void {
        // Queue position is one-based. The next row's index is zero-based.
        const next = Number(reply.queueIndex || 0);
        const row = reply.queueTracks?.[next];
        if (!row) upcoming = null;
        else if (row.index !== undefined) upcoming = row;
        else upcoming = Object.assign({index:next}, row);
    }
    onQueueKeyChanged: Qt.callLater(updateQueue)
    Connections {
        target: root.service
        function onReceived(command: string, reply: var): void {
            if (root.queueKey && (command === "details" || command === "status") && reply.queueTracks)
                root.readQueue(reply);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                objectName: "lineYandexOpen"
                Layout.fillWidth: true
                text: Tr.t("common.yandexMusic")
                leadingGlyph: "music"
                trailingGlyph: "next"
                onClicked: root.openYandex()
            }
            // Opening the full player may pin Yandex over an external stream.
            // Keep a path back to automatic MPRIS selection without an island.
            ActionButton {
                visible: !!root.media.pinned
                Layout.maximumWidth: root.width * .4
                text: root.media.activeExternal?.identity || Tr.t("common.auto")
                onClicked: root.media.pinned = null
            }
        }
        LinePlayer {
            id: cover
            Layout.fillWidth: true
            media: root.media
            expanded: true
            visible: available
            onOpenRequested: root.openYandex()
        }
        ColumnLayout {
            Layout.fillWidth: true
            visible: cover.available && !!root.player?.positionSupported && root.duration > 0
            spacing: 0
            LevelSlider {
                id: seek
                objectName: "lineMediaSeek"
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.expressive ? 30 : 24
                horizontalPadding: 0
                Accessible.name: Tr.t("common.trackPosition")
                to: Math.max(1, root.duration)
                value: Math.min(to, Math.max(0, root.media.position))
                enabled: root.service.selected ? !root.snapshot.streamActive && !root.snapshot.loading : !!root.player?.canSeek
                HoverHandler { enabled: seek.enabled; cursorShape: Qt.PointingHandCursor }
                property bool dragging: false
                function commit(): void {
                    if (!visible || !enabled) return;
                    if (root.service.selected) root.service.send({command:"seek", value:Math.round(value)});
                    else root.player.position = value;
                }
                onMoved: {
                    if (pressed) dragging = true;
                    else commit();
                }
                onPressedChanged: if (!pressed && dragging) {
                    dragging = false;
                    commit();
                }
            }
            RowLayout {
                Layout.fillWidth: true
                IslandLabel {
                    Layout.fillWidth: true
                    font.family: Tokens.numberFont
                    font.pixelSize: Tokens.small
                    color: Tokens.muted
                    text: root.timestamp(seek.pressed ? seek.value : root.media.position)
                }
                IslandLabel {
                    font.family: Tokens.numberFont
                    font.pixelSize: Tokens.small
                    color: Tokens.muted
                    text: root.timestamp(root.duration)
                }
            }
        }
        RowLayout {
            visible: root.showQueue && !!root.upcoming
            Layout.fillWidth: true
            IslandLabel {
                Layout.fillWidth: true
                font.weight: Font.DemiBold
                text: Tr.t("common.nextTrack")
            }
            ActionButton {
                text: Tr.t("common.queue")
                trailingGlyph: "next"
                onClicked: root.openYandex()
            }
        }
        YandexRows {
            visible: root.showQueue && !!root.upcoming
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: root.upcoming ? [root.upcoming] : []
            onChoose: row => root.service.send({command:"play_queue",index:row.index})
        }
        IslandLabel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !(root.showQueue && root.upcoming)
            text: !root.service.selected ? root.player?.identity || Tr.t("common.music")
                : root.service.error || (!root.service.connected ? Tr.t("yandexSignIn.serviceUnavailable")
                    : !root.signedIn ? Tr.t("yandexSignIn.loginOpen")
                    : root.service.sourceLabel || Tr.t("yandexNow.selectTrack"))
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: Tokens.muted
            maximumLineCount: 3
            elide: Text.ElideRight
        }
        ActionButton {
            objectName: "lineWave"
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            enabled: !root.service.loading && !root.snapshot.loading
            selected: true
            text: root.showQueue ? Tr.t("common.myWave") : Tr.t("musicCard.open")
            leadingGlyph: root.showQueue ? "ai_usage" : "music"
            trailingGlyph: root.showQueue ? "play" : "next"
            onClicked: {
                if (root.showQueue) root.service.send({command:"wave"});
                else root.openYandex();
            }
        }
    }
}
