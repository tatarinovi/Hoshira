// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Sorae on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"
import "../../services"
import "../launcher"

Item {
    id: island
    property alias backdrop: background
    IslandBackdrop {
        id: background
        anchors.fill: parent
        radius: island.radius
    }
    property CaptureService recorder: null
    readonly property bool recording: !!recorder?.recording
    property Notices notifications: null
    readonly property bool allowTasks: !recording && online && !errorMessage && !!notifications
        && !(notifications.link.gameQuiet && notifications.link.gameOn(outputName))
    onAllowTasksChanged: if (!allowTasks && pane === "tasks") pane = "home"
    readonly property bool showActivity: online && !recording && !errorMessage
        && !launcherView && !assistantView && pane === "home"
        && !(notifications?.link?.gameQuiet && notifications.link.gameOn(outputName))
    readonly property bool needsDecision: showActivity && !!assistant?.needsDecision
    property var packageProgress: null
    signal openUpdates()
    readonly property bool showingUpdate: showActivity && !needsDecision && !!packageProgress
    readonly property bool generating: showActivity && !showingUpdate && !task && !!assistant?.generating
    readonly property var task: allowTasks && !showingUpdate && !needsDecision && pane === "home" && !launcherView && !assistantView
        ? notifications.tasks[0] ?? null : null
    required property WeatherService weather
    property var calendarService: null
    required property FileShelf shelf
    property string pane: "home"
    readonly property ShelfPane shelfView: dashboard.item as ShelfPane
    property bool shelfSelected: false
    readonly property bool shelfKeyboard: pane === "shelf" && expanded && shelfSelected
        && !shelf.sending && !incoming.containsDrag && shelf.entries.length > 0
    onShelfKeyboardChanged: if (shelfKeyboard) shelfView?.forceActiveFocus()
    onPaneChanged: shelfSelected = false
    required property string outputName
    readonly property bool reducedMotion: Tokens.reducedMotion
        || (!!media?.coreLink?.gamePauseMotion && media.coreLink.gameOn(outputName))
    required property var media
    required property real availableWidth
    required property real availableHeight
    required property real compactLimit
    required property bool atTop
    required property string timeText
    required property date now
    required property bool online
    required property string errorMessage
    required property bool searching
    required property var launcher
    property bool expanded: false
    property bool launcherView: false
    property AssistantService assistant: null
    property bool asking: false
    property bool assistantView: false
    readonly property bool assistantModal: !!(assistantLoader.item as AssistantPane)?.modal
    onAskingChanged: {
        if (asking) {
            pane = "home";
            launcherView = false;
            assistantView = true;
            expanded = true;
        } else if (assistantView) close();
    }
    onSearchingChanged: {
        if (searching) {
            assistantView = false;
            pane = "home";
            launcherView = true;
            expanded = true;
        } else if (launcherView)
            close();
    }
    onBusyChanged: if (!busy) {
        assistantView = false;
        launcherView = false;
        pane = "home";
    }
    readonly property bool popupOpen: pane === "yandex" ? !!(dashboard.item as YandexPane)?.popupOpen
        : !!(dashboard.item as IslandDashboard)?.popupOpen
    readonly property bool typing: pane === "yandex" && !!(dashboard.item as YandexPane)?.editing
    readonly property bool held: hover.hovered || popupOpen || incoming.containsDrag || (expanded && (shelf.sending || typing))
    readonly property bool showingLyrics: !busy && !showingUpdate && !task && !needsDecision && !recording && online
        && !errorMessage && media.playing && !!media.currentLine
    property real lyricReveal: showingLyrics ? 1 : 0
    Behavior on lyricReveal {
        NumberAnimation { duration: island.reducedMotion ? 0 : Tokens.captionMotion; easing.type: Easing.InOutCubic }
    }
    readonly property int captionSize: clockLabel.width < 82 ? 13 : 16
    readonly property string track: media.playing ? media.player.trackTitle : ""
    readonly property string heldTitle: media.controlsVisible ? media.player?.trackTitle ?? "" : ""
    property real naturalWidth: heldTitle ? Math.max(400, Math.min(448, metrics.advanceWidth * 2 + 140)) : 352
    Behavior on naturalWidth {
        NumberAnimation { duration: island.reducedMotion ? 0 : Tokens.captionMotion; easing.type: Easing.InOutCubic }
    }
    readonly property real closedWidth: Math.min(compactLimit, naturalWidth)
    property real openWidth: Math.min(assistantView ? Math.min(880, Math.max(704, Math.round(availableWidth * 0.52))) : pane === "yandex" ? 768 : 680, availableWidth)
    Behavior on openWidth {
        enabled: island.progress === 1 && !island.reducedMotion
        NumberAnimation { duration: Tokens.islandResize; easing.type: Easing.OutCubic }
    }
    property real openHeight: Math.min(availableHeight, assistantView ? availableHeight : launcherView ? ((searchLoader.item as Launcher)?.implicitHeight ?? 382) : pane === "yandex" ? 476 : 422)
    Behavior on openHeight {
        enabled: island.progress === 1 && !island.reducedMotion
        NumberAnimation {
            duration: Tokens.islandResize
            easing.type: Easing.OutCubic
        }
    }
    property real progress: expanded ? 1 : 0
    readonly property bool busy: expanded || progress > 0
    property bool dismissed: false
    function navigateBack(): void {
        if (shelfView?.previewing) shelfView.previewing = false;
        else if (pane === "tasks" || pane === "shelf") pane = "home";
        else if (!(dashboard.item as IslandDashboard)?.back()) close();
    }
    function close(): void {
        dismissed = hover.hovered;
        expanded = false;
    }
    onHeldChanged: if (!held)
        dismissed = false
    Timer {
        interval: Tokens.prefs.hover_ms ?? 400
        running: island.held && !island.expanded && !island.dismissed
        onTriggered: island.expanded = true
    }
    Timer {
        interval: 600
        running: !island.searching && !island.asking && !island.held && island.expanded
        onTriggered: island.expanded = false
    }
    Behavior on progress {
        NumberAnimation {
            duration: island.reducedMotion ? 0 : Tokens.islandMotion
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.32, 0.02, 0.18, 1, 1, 1]
        }
    }
    TextMetrics {
        id: metrics
        text: island.heldTitle
        font.family: Tokens.uiFont
        font.pixelSize: 16
    }
    width: closedWidth + (openWidth - closedWidth) * progress
    height: Tokens.islandHeight + (openHeight - Tokens.islandHeight) * progress
    readonly property real radius: Tokens.islandHeight / 2 + (28 - Tokens.islandHeight / 2) * progress
    HoverHandler {
        id: hover
    }
    Item {
        id: header
        visible: !island.launcherView && !island.assistantView
        width: parent.width
        height: Tokens.islandHeight
        y: island.atTop ? 0 : parent.height - height
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: point => {
                if (island.recording && point.position.x <= clockLabel.width) {
                    island.recorder.stop();
                    return;
                }
                if ((island.needsDecision && point.position.x > fox.x + fox.width)
                        || (island.generating && point.position.x > header.width - 26)) {
                    island.assistant.returnTo(island.outputName);
                    return;
                }
                if (island.showingUpdate && point.position.x > fox.x + fox.width) {
                    island.close();
                    island.openUpdates();
                    return;
                }
                if (island.task && point.position.x > fox.x + fox.width) {
                    island.pane = "tasks";
                    island.expanded = true;
                    return;
                }
                if (island.expanded)
                    island.close();
                else
                    island.expanded = true;
            }
        }
        Text {
            id: clockLabel
            x: island.reducedMotion ? 0 : -18 * island.lyricReveal
            width: Math.max(0, fox.x - header.gutter)
            height: parent.height
            opacity: 1 - island.lyricReveal
            visible: opacity > 0
            text: island.recording ? "■  " + island.recorder.timerText : island.timeText
            Accessible.name: island.recording ? "Остановить запись " + island.recorder.timerText : island.timeText
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
            color: island.recording ? Tokens.warning : island.online ? Tokens.text : Tokens.muted
            font.family: Tokens.numberFont
            font.pixelSize: island.captionSize
            font.features: ({
                    "tnum": 1
                })
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        readonly property real gutter: Math.min(32, Math.max(6, (width - 246) / 4))
        Fox {
            id: fox
            opacity: 1 - island.lyricReveal
            visible: opacity > 0
            active: visible && !island.reducedMotion
            anchors.verticalCenter: parent.verticalCenter
            x: (parent.width - width) / 2
            media: island.media
            lookActive: island.expanded && hover.hovered
            lookPosition: mapFromItem(island, hover.point.position.x, hover.point.position.y)
        }
        Repeater {
            model: [-1, 1]
            Rectangle {
                required property int modelData
                anchors.verticalCenter: parent.verticalCenter
                x: header.width / 2 + modelData * (fox.width / 2 + header.gutter)
                width: 1
                height: 14
                color: Tokens.islandBorder
                opacity: 1 - island.lyricReveal
                visible: opacity > 0
            }
        }
        Item {
            id: update
            objectName: "islandUpdate"
            readonly property var step: island.packageProgress
            readonly property string stage: ({
                prepare: "Подготовка", auth: "Запрос прав", sync: "Синхронизация",
                download: "Загрузка", build: "Сборка AUR", install: "Установка", hooks: "Завершение"
            })[step?.phase] ?? "Обновление"
            visible: island.showingUpdate && opacity > 0
            opacity: 1 - island.lyricReveal
            anchors.right: parent.right
            anchors.rightMargin: 16
            width: Math.max(0, clockLabel.width - 26)
            height: parent.height
            Accessible.name: "Открыть обновления. " + stage + " " + count.text
            Text {
                objectName: "islandUpdatePhase"
                width: Math.max(0, parent.width - count.width - (count.width ? 5 : 0))
                height: parent.height - 4
                text: update.stage + (parent.width > 175 && update.step?.name ? " · " + update.step.name : "")
                textFormat: Text.PlainText
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.label
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 11
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: count.width ? Text.AlignLeft : Text.AlignHCenter
                color: Tokens.text
            }
            Text {
                id: count
                objectName: "islandUpdateCount"
                anchors.right: parent.right
                height: parent.height - 4
                width: Math.min(implicitWidth, parent.width)
                text: !update.step?.total ? "" : update.step.current + (update.step.percent ? "%" : "/" + update.step.total)
                font.family: Tokens.numberFont
                font.features: ({"tnum": 1})
                font.pixelSize: Tokens.label
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                color: Tokens.accent
            }
            UpdateProgress {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                width: parent.width
                height: 2
                step: update.step
                reducedMotion: island.reducedMotion
            }
        }
        Row {
            id: taskLabel
            objectName: "islandTask"
            visible: !!island.task && opacity > 0
            opacity: 1 - island.lyricReveal
            width: Math.max(0, clockLabel.width - 18)
            anchors.right: parent.right
            anchors.rightMargin: 10
            height: parent.height
            spacing: 4
            Text {
                width: Math.max(0, taskLabel.width - percentLabel.implicitWidth - taskLabel.spacing)
                height: parent.height
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.label
                textFormat: Text.PlainText
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
                color: Tokens.text
                text: island.task?.notice?.summary || island.task?.sender || ""
            }
            Text {
                id: percentLabel
                height: parent.height
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.label
                font.weight: Font.DemiBold
                color: Tokens.accent
                verticalAlignment: Text.AlignVCenter
                text: island.task ? "· " + island.task.percent + " %" : ""
            }
        }
        Text {
            objectName: "assistantDecision"
            visible: island.needsDecision && opacity > 0
            opacity: 1 - island.lyricReveal
            anchors.right: parent.right
            anchors.rightMargin: 10
            height: parent.height
            width: Math.max(0, clockLabel.width - 16)
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.label
            font.weight: Font.Medium
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 11
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: Tokens.accent
            text: width < 134 ? "Подтверждение" : "Нужно подтверждение"
            Accessible.name: "Открыть запрос OpenCode"
        }
        Rectangle {
            objectName: "assistantGenerating"
            visible: island.generating
            width: 7
            height: width
            radius: width / 2
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            color: Tokens.accent
            Accessible.name: "OpenCode готовит ответ"
        }
        MarqueeText {
            opacity: 1 - island.lyricReveal
            visible: !island.showingUpdate && !island.task && !island.needsDecision && opacity > 0
            font.pixelSize: !!island.errorMessage ? Tokens.body : island.captionSize
            centered: true
            anchors.right: parent.right
            anchors.rightMargin: island.generating ? 23 : 10
            height: parent.height
            width: Math.max(0, clockLabel.width - (island.generating ? 33 : 20))
            ink: island.errorMessage ? Tokens.warning : Tokens.muted
            text: island.errorMessage || (!island.online ? "Нет связи" : island.heldTitle && !island.busy ? island.heldTitle : Qt.locale("ru_RU").toString(island.now, ({"short":"dd MMM","weekday":"ddd, d MMM","numeric":"dd.MM","iso":"yyyy-MM-dd"})[Tokens.prefs.date_format] ?? "dd MMM"))
        }
        CompactLine {
            objectName: "compactMusicLyrics"
            x: 22
            width: Math.max(0, header.width - 44)
            height: header.height
            opacity: island.lyricReveal
            visible: opacity > 0
            media: island.media
            pixelSize: island.captionSize
        }
    }
    DropArea {
        id: incoming
        anchors.fill: parent
        enabled: !island.launcherView && !island.assistantView && !island.shelf.sending
        onEntered: event => {
            if (event.source || !(event.supportedActions & Qt.CopyAction) || !event.formats.includes("text/uri-list")) {
                event.accepted = false;
                return;
            }
            event.accept(Qt.CopyAction);
            island.dismissed = false;
            island.pane = "shelf";
            island.expanded = true;
        }
        onDropped: event => {
            if (island.shelf.add(event.urls)) {
                event.accept(Qt.CopyAction);
                island.shelfView?.choose(0);
                island.shelfSelected = true;
            }
            else event.accepted = false;
        }
    }
    Loader {
        id: dashboard
        active: island.busy && !island.launcherView && !island.assistantView
        visible: opacity > 0
        clip: true
        opacity: Math.max(0, (island.progress - 0.72) / 0.28)
        scale: island.reducedMotion ? 1 : Math.min(0.94 + 0.06 * opacity, island.width / island.openWidth)
        transformOrigin: island.atTop ? Item.Top : Item.Bottom
        enabled: island.expanded && island.progress === 1
        width: island.openWidth - 36
        height: Math.max(0, island.height - Tokens.islandHeight - 24)
        x: (island.width - width) / 2
        y: island.atTop ? Tokens.islandHeight + 4 : 20
        onLoaded: if (island.progress === 1 && !island.reducedMotion) fadeIn.restart()
        NumberAnimation {
            id: fadeIn
            target: dashboard.item
            property: "opacity"
            from: 0
            to: 1
            duration: Tokens.islandFade
            easing.type: Easing.OutQuad
        }
        sourceComponent: island.pane === "tasks" ? tasksPage : island.pane === "yandex" ? yandexPage : island.pane === "weather" ? weatherPage : island.pane === "shelf" ? shelfPage : homePage
    }
    Component {
        id: tasksPage
        TaskPane {
            notifications: island.notifications
            onBack: island.pane = "home"
        }
    }
    Component {
        id: homePage
        IslandDashboard {
            calendarService: island.calendarService
            media: island.media
            now: island.now
            weather: island.weather
            onShowYandex: island.pane = "yandex"
            onShowWeather: island.pane = "weather"
        }
    }
    Component {
        id: yandexPage
        YandexPane {
            media: island.media
            onBack: island.pane = "home"
        }
    }
    Component {
        id: weatherPage
        WeatherPane {
            weather: island.weather
            onBack: island.pane = "home"
        }
    }
    Component {
        id: shelfPage
        ShelfPane {
            shelf: island.shelf
            receiving: incoming.containsDrag
            executable: island.media?.coreLink?.executable || "sorae"
            onRequestFocus: {
                island.shelfSelected = true;
                forceActiveFocus();
            }
            Keys.onPressed: event => {
                if (event.modifiers === Qt.NoModifier && island.shelfKeyboard)
                    event.accepted = handleKey(event.key);
            }
            onBack: island.pane = "home"
        }
    }
    Loader {
        id: assistantLoader
        anchors.fill: parent
        active: island.assistantView
        enabled: island.asking
        focus: island.asking
        opacity: Math.max(0, (island.progress - 0.55) / 0.45)
        scale: island.reducedMotion ? 1 : 0.96 + 0.04 * opacity
        transformOrigin: island.atTop ? Item.Top : Item.Bottom
        clip: true
        onLoaded: (item as AssistantPane).focusInput()
        sourceComponent: AssistantPane {
            service: island.assistant
            timeText: island.timeText
        }
    }
    Loader {
        id: searchLoader
        anchors.fill: parent
        active: island.launcherView
        enabled: island.searching
        focus: island.searching
        opacity: Math.max(0, (island.progress - 0.55) / 0.45)
        scale: island.reducedMotion ? 1 : 0.96 + 0.04 * opacity
        transformOrigin: island.atTop ? Item.Top : Item.Bottom
        clip: true
        onLoaded: (item as Launcher).forceActiveFocus()
        sourceComponent: Launcher {
            service: island.launcher
            atTop: island.atTop
        }
    }
}
