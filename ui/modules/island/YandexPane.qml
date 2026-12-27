pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

ColumnLayout {
    id: view
    required property var media
    readonly property var service: media.yandex
    readonly property var stateData: service.snapshot
    readonly property bool signedIn: service.connected && !!stateData.authenticated
    readonly property bool narrow: width < 550
    readonly property bool editing: searchLoader.active && (searchLoader.item as YandexBrowse)?.editing === true
    readonly property bool popupOpen: playback.popupOpen
    property int tab: 0
    property bool lyrics: false
    property var lines: []
    property bool timed: false
    property int lyricRetries: 0
    property string lyricMessage: ""
    readonly property string trackId: String(stateData.trackId || "")
    signal back()
    spacing: 9

    Component.onCompleted: service.viewOpen = true
    Component.onDestruction: if (service) service.viewOpen = false
    onSignedInChanged: if (!signedIn) {
        tab = 0;
        lyrics = false;
        lines = [];
    }
    function playWave(): void {
        service.send({command:"wave"});
        tab = 0;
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
        lyricMessage = trackId ? "Загрузка…" : "Выберите трек";
        if (lyrics && trackId)
            service.send({command:"lyrics"});
    }
    property int previousTab: 0
    onTabChanged: {
        if (tab !== 0) lyrics = false;
        transition.stop();
        if (signedIn && !Tokens.reducedMotion) {
            offset.from = tab > previousTab ? 14 : -14;
            transition.restart();
        }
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
            duration: Tokens.revealMotion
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
            view.lyricMessage = reply.error || "Текст недоступен";
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        YandexButton {
            objectName: "musicBack"
            symbol: "back"
            text: "Вернуться в остров"
            onClicked: view.back()
        }
        IslandLabel {
            visible: !view.signedIn
            text: "Яндекс Музыка"
            font.pixelSize: Tokens.subtitle
            Layout.leftMargin: 8
        }
        Item { Layout.fillWidth: true; visible: view.signedIn }
        Repeater {
            model: view.signedIn ? ["Сейчас", "Медиатека", "Поиск"] : []
            AbstractButton {
                id: item
                HoverHandler { enabled: item.enabled; cursorShape: Qt.PointingHandCursor }
                objectName: "yandexTab-" + index
                required property string modelData
                required property int index
                Layout.preferredWidth: title.implicitWidth + (view.narrow ? 12 : 36)
                Layout.minimumWidth: 0
                implicitHeight: 34
                hoverEnabled: true
                Accessible.name: modelData
                onClicked: {
                    if (view.tab === index && index === 1) {
                        const browser = searchLoader.item as YandexBrowse;
                        if (browser) {
                            browser.previous = [];
                            browser.route = {kind:"root"};
                        }
                    } else view.tab = index;
                }
                contentItem: IslandLabel {
                    id: title
                    text: item.modelData
                    font.pixelSize: view.narrow ? Tokens.caption : Tokens.body
                    font.weight: view.tab === item.index ? Font.DemiBold : Font.Normal
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }
                background: Rectangle {
                    color: item.hovered || item.visualFocus ? Tokens.hover : "transparent"
                    radius: Tokens.gap
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width; height: 2; radius: 1
                        color: Tokens.accent
                        opacity: view.tab === item.index ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
                    }
                }
            }
        }
        Item { Layout.fillWidth: true }
        YandexButton {
            objectName: "musicOptions"
            visible: view.signedIn
            symbol: "settings"
            text: "Настройки плеера"
            accent: view.tab === 3
            onClicked: view.tab = view.tab === 3 ? 0 : 3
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
            text: "Повторить"
            visible: !!view.stateData.stopped && !!view.stateData.error && !view.stateData.playing && !!view.stateData.title
            enabled: !view.service.loading
            onClicked: view.service.player.togglePlaying()
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !view.signedIn
        spacing: 12
        Item { Layout.fillHeight: true }
        MusicWave {
            visible: view.height > 290
            Layout.preferredHeight: 72
            Layout.fillWidth: true
        }
        IslandLabel {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Tokens.subtitle
            text: !view.service.connected ? view.service.loading ? "Подключение…" : "Служба недоступна"
                : view.stateData.authCode ? "Скопируйте код и введите его на сайте Яндекса"
                : view.stateData.connecting ? "Подключение…" : "Вход в Яндекс Музыку"
        }
        RowLayout {
            visible: !!view.stateData.authCode
            Layout.alignment: Qt.AlignHCenter
            spacing: 12
            ActionButton {
                id: codeButton
                objectName: "copyMusicCode"
                readonly property string code: String(view.stateData.authCode || "")
                onCodeChanged: copied.stop()
                text: copied.running ? "Скопировано" : code
                Accessible.name: "Скопировать код входа"
                leadingGlyph: copied.running ? "check" : "clipboard"
                enabled: !!code
                selected: true
                Layout.preferredWidth: 152
                onClicked: {
                    Quickshell.clipboardText = code;
                    copied.restart();
                }
                Timer { id: copied; interval: 1500 }
            }
            AbstractButton {
                id: deviceLink
                HoverHandler { enabled: deviceLink.enabled; cursorShape: Qt.PointingHandCursor }
                objectName: "openMusicDevice"
                readonly property string address: "https://ya.ru/device"
                implicitHeight: 36
                implicitWidth: label.implicitWidth + 12
                hoverEnabled: true
                Accessible.name: "Открыть ya.ru/device"
                onClicked: Qt.openUrlExternally(address)
                contentItem: IslandLabel {
                    id: label
                    text: "ya.ru/device"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: deviceLink.hovered ? Tokens.text : Tokens.accent
                    font.underline: true
                }
            }
        }
        IslandLabel {
            objectName: "musicConnection"
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            color: Tokens.muted
            visible: !!text
            text: !view.service.connected ? view.service.loading ? "" : view.service.startError || "Запустите Яндекс Music Server, чтобы открыть плеер."
                : view.service.error || (view.stateData.authCode ? "" :
                    view.stateData.authExpired ? "Время действия кода истекло" : "Подтвердите вход по коду, чтобы открыть свою медиатеку.")
        }
        ActionButton {
            objectName: "connectMusic"
            Layout.alignment: Qt.AlignHCenter
            enabled: !view.service.loading && !view.stateData.connecting
            text: !view.service.connected ? "Запустить службу" : view.stateData.authPending ? "Отмена" : "Получить код"
            onClicked: {
                if (!view.service.connected) view.service.startServer();
                else view.service.send({ command: view.stateData.authPending ? "auth_cancel" : "auth" });
            }
        }
        Item { Layout.fillHeight: true }
    }
    RowLayout {
        visible: view.signedIn && view.tab === 0
        opacity: view.pageOpacity
        transform: slide
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 16
        Item {
            visible: !view.narrow && view.height > 265
            Layout.fillWidth: true
            Layout.preferredWidth: 410
            Layout.fillHeight: true
            IslandLabel {
                id: source
                objectName: "musicSource"
                width: parent.width
                height: queueTabs.height
                visible: !!text
                text: view.service.sourceLabel || ""
                color: Tokens.accent
                font.pixelSize: Tokens.body
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            YandexPlayback {
                id: playback
                width: parent.width
                y: Math.max(source.visible ? source.height + 4 : 0, (parent.height - height) / 2)
                artSize: Math.max(0, Math.min(196, view.height - 185, view.width - 502))
                media: view.media
                onStartWave: view.playWave()
                onBrowse: (kind,value) => {
                    view.tab = 1;
                    const browser = searchLoader.item as YandexBrowse;
                    browser?.fromPlayer(kind,value);
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 250
            spacing: 7
            RowLayout {
                id: queueTabs
                Layout.fillWidth: true
                ActionButton {
                    objectName: "musicQueueButton"
                    text: "Очередь"
                    Layout.fillWidth: true
                    selected: !view.lyrics
                    onClicked: view.lyrics = false
                }
                ActionButton {
                    objectName: "lyricsButton"
                    text: "Текст"
                    Layout.fillWidth: true
                    selected: view.lyrics
                    onClicked: view.lyrics = true
                }
            }
            YandexRows {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !view.lyrics
                queue: true
                objectName: "yandexQueue"
                model: view.stateData.queueTracks ?? []
                emptyText: view.stateData.loading ? "Загрузка…" : "Выберите трек в медиатеке или поиске"
                playingIndex: Number(view.stateData.queueIndex || 0) - 1
                onChoose: (row,index) => view.service.send({command:"play_queue",index:row.index ?? index})
            }
            ListView {
                id: lyricList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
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
                currentIndex: {
                    if (!synced) return -1;
                    const now = position;
                    for (let i=view.lines.length-1;i>=0;i--) {
                        const t = view.lines[i].time;
                        if (typeof t === "number" && t >= 0 && t <= now) return i;
                    }
                    return -1;
                }
                function follow(): void {
                    if (!synced || moving || !currentItem) return;
                    const y = currentItem.y + (currentItem.height - height) / 2;
                    scroll.stop();
                    scroll.to = Math.max(originY, Math.min(originY + contentHeight - height, y));
                    scroll.start();
                }
                NumberAnimation {
                    id: scroll
                    target: lyricList
                    property: "contentY"
                    duration: Tokens.islandMotion
                    easing.type: Easing.InOutCubic
                }
                onCurrentIndexChanged: {
                    scroll.stop();
                    if (currentIndex >= 0) Qt.callLater(follow);
                }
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
                    readonly property real peak: lyricList.synced ? 1.28 : 1
                    width: lyricList.width
                    height: Math.ceil(verse.implicitHeight * peak)
                    IslandLabel {
                        id: verse
                        anchors.verticalCenter: parent.verticalCenter
                        width: line.width / line.peak
                        transformOrigin: Item.Left
                        scale: line.distance === 0 ? line.peak : line.distance === 1 ? 1.12 : 1
                        text: line.modelData.text || ""
                        color: line.distance === 0 ? Tokens.accent : Tokens.text
                        opacity: line.distance < 1 ? 1 : line.distance === 1 ? 0.88 : 0.68
                        Behavior on scale {
                            NumberAnimation { duration: Tokens.overviewMotion; easing.type: Easing.InOutCubic }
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
    Loader {
        id: searchLoader
        Layout.fillWidth: true
        Layout.fillHeight: true
        active: view.signedIn && (view.tab === 1 || view.tab === 2)
        visible: active
        opacity: view.pageOpacity
        transform: slide
        sourceComponent: YandexBrowse {
            service: view.service
            searching: view.tab === 2
            onSearchingChanged: {
                route = {kind:"root"};
                previous = [];
            }
            onShowNow: view.tab = 0
        }
    }
    Flickable {
        visible: view.signedIn && view.tab === 3
        opacity: view.pageOpacity
        transform: slide
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: options.implicitHeight
        clip: true
        ColumnLayout {
            id: options
            width: parent.width
            spacing: 10
            IslandLabel { text: view.stateData.authLogin || "Яндекс Музыка"; font.pixelSize: Tokens.subtitle }
            IslandLabel { text: "Качество звука"; color: Tokens.muted }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [["economy","Экономия"],["best","Лучшее"],["lossless","Lossless"]]
                    ActionButton {
                        required property var modelData
                        selected: (view.stateData.preferences?.audioQuality ?? "best") === modelData[0]
                        text: modelData[1]
                        onClicked: view.service.send({command:"setting",key:"audioQuality",value:modelData[0]})
                    }
                }
            }
            ActionButton {
                objectName: "autoBarLyrics"
                text: "Загружать текст для острова"
                selected: !!view.stateData.preferences?.showBarLyrics
                onClicked: view.service.send({command:"setting",key:"showBarLyrics",value:String(!selected)})
            }
            ActionButton {
                objectName: "externalBarLyrics"
                visible: !!view.media.coreLink && !!view.stateData.preferences?.showBarLyrics
                text: "Искать в LRCLIB, если нет титров"
                selected: !!view.media.coreLink?.preferences?.lyrics_lrclib
                enabled: !!view.media.coreLink?.ready && !view.media.coreLink?.needsUpdate
                onClicked: view.media.coreLink.setOption("lyrics_lrclib", !selected)
            }
            IslandLabel {
                visible: !!view.media.coreLink && !!view.stateData.preferences?.showBarLyrics
                Layout.fillWidth: true
                color: Tokens.muted
                text: "При включении LRCLIB получит название трека, исполнителя и длительность."
            }
            IslandLabel { text: "Восстанавливать при запуске"; color: Tokens.muted }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [["restoreQueue","Очередь"],["restorePosition","Позицию"],["restoreVolume","Громкость"]]
                    ActionButton {
                        required property var modelData
                        selected: view.stateData.preferences?.[modelData[0]] ?? true
                        text: modelData[1]
                        onClicked: view.service.send({command:"setting",key:modelData[0],value:String(!selected)})
                    }
                }
            }
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 64
        visible: view.signedIn
        radius: Tokens.radius
        color: Qt.alpha(Tokens.panel, 0.45)
        YandexPlayback {
            anchors.fill: parent
            anchors.margins: 9
            media: view.media
            compact: true
            onShowNow: { view.tab = 0; view.lyrics = false; }
            onStartWave: view.playWave()
        }
    }
}
