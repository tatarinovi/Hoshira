pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

ColumnLayout {
    id: view
    required property var media
    readonly property var service: media.yandex
    readonly property var stateData: service.snapshot
    readonly property bool signedIn: service.connected && !!stateData.authenticated
    // The small transport replaces the full player when the queue needs the whole width.
    readonly property bool narrow: width < 550 || height < 324
    readonly property bool showFooter: signedIn && (tab !== 0 || narrow)
    readonly property YandexBrowse browser: searchLoader.item as YandexBrowse
    readonly property bool editing: tab === 2 && !!browser?.editing
    readonly property bool popupOpen: nowPage.popupOpen
    property int section: 0
    property bool settingsOpen: false
    readonly property int tab: settingsOpen ? 3 : section
    property bool lyrics: false
    property var lines: []
    property bool timed: false
    property int lyricRetries: 0
    property string lyricMessage: ""
    readonly property string trackId: String(stateData.trackId || "")
    signal back()
    property string returnLabel: Tr.t("yandexPane.returnIsland")
    spacing: 9

    Component.onCompleted: service.viewOpen = true
    Component.onDestruction: if (service) service.viewOpen = false
    onSignedInChanged: if (!signedIn) {
        settingsOpen = false;
        section = 0;
        lyrics = false;
        lines = [];
    }
    function openTab(index: int): void {
        if (browser && index !== 0 && (!settingsOpen || section !== index)) browser.reset();
        section = index;
        settingsOpen = false;
    }
    function playWave(): void {
        service.send({command:"wave"});
        openTab(0);
    }
    function navigateBack(): void {
        if (popupOpen) nowPage.dismissPopup();
        else if (settingsOpen) settingsOpen = false;
        else if (browser?.canGoBack) browser.back();
        else if (lyrics) lyrics = false;
        else back();
    }
    Timer {
        id: retryLyrics
        interval: 800
        onTriggered: if (view.lyrics && view.trackId && view.signedIn && view.tab === 0)
            view.service.send({command:"lyrics"})
    }
    function fetchLyrics(): void {
        retryLyrics.stop();
        lyricRetries = 0;
        lines = [];
        lyricMessage = trackId ? Tr.t("common.loading") : Tr.t("common.selectTrack");
        if (lyrics && trackId)
            service.send({command:"lyrics"});
    }
    property int previousTab: 0
    function reveal(forward: bool): void {
        transition.stop();
        if (signedIn && !Tokens.reducedMotion) {
            offset.from = forward ? 14 : -14;
            transition.restart();
        }
    }
    onTabChanged: {
        if (tab !== 0) lyrics = false;
        reveal(tab > previousTab);
        previousTab = tab;
    }
    Translate { id: slide }
    property real pageOpacity: 1
    ParallelAnimation {
        id: transition
        alwaysRunToEnd: false
        NumberAnimation {
            id: offset
            target: slide
            property: "x"
            to: 0
            duration: Tokens.musicReveal
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: view
            property: "pageOpacity"
            from: 0.44
            to: 1
            duration: Tokens.fade
            easing.type: Easing.OutQuad
        }
        onStopped: { slide.x = 0; view.pageOpacity = 1; }
    }
    onTrackIdChanged: if (lyrics) fetchLyrics()
    onLyricsChanged: fetchLyrics()
    Connections {
        target: view.service
        function onReceived(command: string, reply: var): void {
            if (command !== "lyrics" || !view.lyrics || (reply.trackId && String(reply.trackId) !== view.trackId))
                return;
            if (reply.loading && view.lyricRetries < 10) {
                ++view.lyricRetries;
                retryLyrics.restart();
                return;
            }
            view.lines = reply.lines ?? [];
            view.timed = reply.synced !== false && view.lines.some(row => typeof row.time === "number" && row.time >= 0);
            view.lyricMessage = reply.error || Tr.t("yandexPane.textUnavailable");
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 38 + Math.max(0, Tokens.delta)
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Qt.alpha(Tokens.text, 0.12)
        }
        YandexButton {
            id: backButton
            objectName: "musicBack"
            anchors.verticalCenter: parent.verticalCenter
            flat: true
            symbol: "back"
            text: view.settingsOpen || view.browser?.canGoBack || view.lyrics ? Tr.t("common.back") : view.returnLabel
            onClicked: view.navigateBack()
        }
        IslandLabel {
            visible: !view.signedIn
            anchors.left: backButton.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: Tr.t("common.yandexMusic")
            font.pixelSize: Tokens.subtitle
            font.weight: Font.DemiBold
        }
        RowLayout {
            id: tabs
            visible: view.signedIn
            spacing: view.narrow ? 2 : 9
            anchors.centerIn: parent
            height: parent.height
            width: Math.max(0, Math.min(implicitWidth, parent.width - 80))
            Repeater {
                model: [Tr.t("yandexPane.now"), Tr.t("yandexPane.library"), Tr.t("common.search")]
                AbstractButton {
                    id: item
                    required property string modelData
                    required property int index
                    readonly property bool selected: view.tab === index
                    objectName: "yandexTab-" + index
                    Layout.preferredWidth: title.implicitWidth + (view.narrow ? 16 : 32)
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    hoverEnabled: true
                    Accessible.name: modelData
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: view.openTab(index)
                    contentItem: IslandLabel {
                        id: title
                        text: item.modelData
                        font.pixelSize: view.narrow ? Tokens.label : Tokens.body + 1
                        font.weight: item.selected ? Font.DemiBold : Font.Medium
                        color: item.selected ? Tokens.text : Tokens.muted
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        lineHeight: 1
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }
                    background: Item {
                        HoverFill {
                            anchors.fill: parent
                            anchors.bottomMargin: 3
                            radius: Tokens.corner(Tokens.gap)
                            targetColor: item.hovered || item.visualFocus ? Tokens.hover : "transparent"
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.max(0, parent.width - (view.narrow ? 4 : 12))
                            height: 3
                            radius: 1.5
                            color: Tokens.accent
                            opacity: item.selected ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
                        }
                    }
                }
            }
        }
        YandexButton {
            id: options
            objectName: "musicOptions"
            visible: view.signedIn
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            flat: true
            symbol: "settings"
            text: Tr.t("common.playerSettings")
            contentItem: YandexIcon {
                kind: "settings"
                size: 20
                ink: view.settingsOpen || options.hovered ? Tokens.accent : Tokens.text
            }
            onClicked: view.settingsOpen = !view.settingsOpen
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: view.signedIn && !!view.service.error
        IslandLabel {
            Layout.fillWidth: true
            text: view.service.error
            color: Tokens.warning
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        ActionButton {
            objectName: "musicRetry"
            text: Tr.t("common.retry")
            visible: !!view.stateData.stopped && !!view.stateData.error && !view.stateData.playing && !!view.stateData.title
            enabled: !view.service.loading
            onClicked: view.service.player.togglePlaying()
        }
    }
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        opacity: view.pageOpacity
        transform: slide
        clip: true

        Loader {
            anchors.fill: parent
            active: !view.signedIn
            sourceComponent: YandexSignIn { service: view.service }
        }
        YandexNow {
            id: nowPage
            anchors.fill: parent
            visible: view.signedIn && view.tab === 0
            service: view.service
            narrow: view.narrow
            lyrics: view.lyrics
            lines: view.lines
            timed: view.timed
            lyricMessage: view.lyricMessage
            onSetLyrics: show => view.lyrics = show
            onStartWave: view.playWave()
            onBrowse: (kind, value) => {
                view.openTab(1);
                view.browser?.fromPlayer(kind, value);
            }
        }
        Loader {
            id: searchLoader
            anchors.fill: parent
            active: view.signedIn && (view.section === 1 || view.section === 2)
            visible: active && !view.settingsOpen
            sourceComponent: YandexBrowse {
                service: view.service
                searching: view.section === 2
                onShowNow: view.openTab(0)
            }
        }
        Loader {
            anchors.fill: parent
            active: view.signedIn && view.settingsOpen
            sourceComponent: YandexSettings { media: view.media }
        }
    }
    Rectangle {
        objectName: "musicFooter"
        Layout.fillWidth: true
        Layout.preferredHeight: 64
        visible: view.showFooter
        radius: Tokens.radius
        color: Qt.alpha(Tokens.text, 0.055)
        border.width: 1
        border.color: Qt.alpha(Tokens.text, 0.09)
        YandexPlayback {
            anchors.fill: parent
            anchors.margins: 10
            service: view.service
            compact: true
            onShowNow: { view.openTab(0); view.lyrics = false; }
            onStartWave: view.playWave()
        }
    }
}
