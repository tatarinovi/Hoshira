// SPDX-License-Identifier: GPL-3.0-only
// Adapted from Nayori for Hoshira on 2026-12-27. See LICENSES/Nayori.md.
pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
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
    property Notices notifications: null
    property var packageProgress: null
    signal openUpdates()
    signal openClockSettings(string field)
    function configureClock(field: string): void {
        close();
        openClockSettings(field);
    }
    LiveActivities {
        id: live
        recorder: island.recorder
        assistant: island.assistant
        update: island.packageProgress
        kitty: island.allowTasks ? island.notifications.kitty : null
        tasks: island.allowTasks ? island.notifications.tasks.concat(island.notifications.link.progressTasks) : []
        quiet: !island.online || !!island.errorMessage
            || !!(island.notifications?.link?.gameQuiet && island.notifications.link.gameOn(island.outputName))
        hasWeather: Number.isFinite(island.weather?.temperature)
        hasTrack: !!island.heldTitle
        compact: !island.busy && island.visible && !island.showingLyrics
            && (island.online && !island.errorMessage || !!island.recorder?.recording)
    }
    readonly property bool showingActivity: live.activity && pane === "home" && !launcherView && !assistantView
    readonly property bool needsDecision: showingActivity && live.selected === "assistant" && live.decision
    readonly property bool generating: showingActivity && live.selected === "assistant" && live.answering
    readonly property var task: showingActivity ? live.task : null
    function activateActivity(key: string, fromCard: bool): void {
        if (!live.keys.includes(key)) return;
        if (key === "record") {
            if (fromCard) recorder?.stop();
            else expanded = true;
        } else if (key === "kitty") {
            notifications.kitty.dismiss();
        } else if (key === "assistant") {
            assistant?.returnTo(outputName);
        } else if (key === "update") {
            close();
            openUpdates();
        } else if (key.startsWith("task:")) {
            pane = "tasks";
            expanded = true;
        }
    }
    readonly property bool allowTasks: !live.quiet && !!notifications?.canShowProgress
        && !notifications.link.conceals("notifications", outputName)
    onAllowTasksChanged: if (!allowTasks && pane === "tasks") pane = "home"
    required property WeatherService weather
    property var calendarService: null
    required property FileShelf shelf
    property string pane: "home"
    readonly property IslandDashboard homeView: dashboard.item as IslandDashboard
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
        : !!homeView?.popupOpen
    readonly property bool typing: pane === "yandex" && !!(dashboard.item as YandexPane)?.editing
    readonly property bool held: hover.hovered || popupOpen || incoming.containsDrag || (expanded && (shelf.sending || typing))
    readonly property bool showingLyrics: !live.settings?.hidden?.includes("track") && !busy && !live.keys.length && online
        && !errorMessage && media.playing && !!media.currentLine
    property real lyricReveal: showingLyrics ? 1 : 0
    Behavior on lyricReveal {
        NumberAnimation { duration: island.reducedMotion ? 0 : Tokens.captionMotion; easing.type: Easing.InOutCubic }
    }
    readonly property int captionSize: clockLabel.width < 82 ? 13 : 16
    readonly property string track: media.playing ? media.player.trackTitle : ""
    readonly property string heldTitle: media.controlsVisible && !live.settings?.hidden?.includes("track") ? media.player?.trackTitle ?? "" : ""
    FontMetrics {
        id: activityFont
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
    }
    FontMetrics {
        id: numberFont
        font.family: Tokens.numberFont
        font.pixelSize: Tokens.label
        font.weight: Font.DemiBold
    }
    // Reserve both halves symmetrically. A turn of the carousel never changes the width.
    readonly property int activityWidth: {
        let content = 0;
        if (live.keys.includes("record"))
            content = 16 + activityFont.advanceWidth(Tr.t("common.recording")) + 12 + numberFont.advanceWidth("00:00");
        if (live.keys.includes("assistant"))
            content = Math.max(content, live.decision ? activityFont.advanceWidth(Tr.t("common.confirmation")) : 24 + activityFont.advanceWidth("OpenCode"));
        if (live.keys.includes("kitty") && live.kitty)
            content = Math.max(content, activityFont.advanceWidth(live.kitty.label) + 12 + numberFont.advanceWidth(live.kitty.elapsed));
        if (live.keys.includes("update")) {
            const total = packageProgress?.total ?? 0;
            const counter = packageProgress?.percent ? "100%" : total ? total + "/" + total : "";
            content = Math.max(content, activityFont.advanceWidth(live.stage) + (counter ? 12 + numberFont.advanceWidth(counter) : 0));
        }
        if (!live.quiet && !live.settings?.hidden?.includes("tasks")) {
            for (const entry of live.tasks) {
                const title = entry.title || entry.notice?.summary || entry.sender || "";
                content = Math.max(content, activityFont.advanceWidth(title.slice(0, 48)) + 12 + numberFont.advanceWidth("100%"));
            }
        }
        return Math.max(380, Math.min(448, fox.width + 2 * (32 + 36 + Math.ceil(content))));
    }
    readonly property bool clockOnly: online && !errorMessage && !live.rotation.length && !busy
    property real naturalWidth: clockOnly ? 176 : Math.max(live.keys.length ? activityWidth : 352,
        heldTitle ? Math.max(400, Math.min(448, metrics.advanceWidth * 2 + 140)) : 352)
    Behavior on naturalWidth {
        NumberAnimation { duration: island.reducedMotion ? 0 : Tokens.captionMotion; easing.type: Easing.InOutCubic }
    }
    readonly property real closedWidth: Math.min(compactLimit, naturalWidth)
    readonly property real musicWidth: Math.min(availableWidth, 768)
    readonly property real musicHeight: Math.min(availableHeight, 476)
    readonly property bool resizingHome: !assistantView && !launcherView && !!homeView && !homeView.fullCalendar
    readonly property int resizeTime: pane === "yandex" ? Tokens.islandMotion : Tokens.islandResize
    property real openWidth: Math.min(availableWidth,
        assistantView ? Math.min(880, Math.max(704, Math.round(availableWidth * 0.52)))
        : pane === "yandex" ? musicWidth : homeView?.preferredWidth ?? 680)
    Behavior on openWidth {
        enabled: island.progress === 1 && !island.reducedMotion
        NumberAnimation { duration: island.resizeTime; easing.type: Easing.OutCubic }
    }
    property real openHeight: Math.min(availableHeight, assistantView ? availableHeight
        : launcherView ? ((searchLoader.item as Launcher)?.implicitHeight ?? 382)
        : pane === "yandex" ? musicHeight : homeView?.preferredHeight ?? 422)
    Behavior on openHeight {
        enabled: island.progress === 1 && !island.reducedMotion
        NumberAnimation {
            duration: island.resizingHome ? island.homeView.resizeTime : island.resizeTime
            easing.type: island.resizingHome ? Easing.InOutSine : Easing.OutCubic
        }
    }
    property real progress: expanded ? 1 : 0
    readonly property bool busy: expanded || progress > 0
    property bool dismissed: false
    function navigateBack(): void {
        if (shelfView?.previewing) shelfView.previewing = false;
        else if (pane === "yandex") (dashboard.item as YandexPane)?.navigateBack();
        else if (pane === "tasks" || pane === "shelf") pane = "home";
        else if (!homeView?.back()) close();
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
    readonly property real radius: Math.min(height / 2, Tokens.corner(Tokens.islandHeight / 2 + (28 - Tokens.islandHeight / 2) * progress))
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
            acceptedButtons: Qt.MiddleButton
            enabled: (Tokens.prefs.island?.shelf_middle ?? true) && !island.shelf.sending
            onTapped: {
                island.pane = "shelf";
                island.expanded = true;
                island.shelfSelected = true;
                island.shelfView?.forceActiveFocus();
            }
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: point => {
                if (stopRecording.visible && point.position.x >= stopRecording.x) return;
                if (island.showingActivity && island.progress < 0.5 && point.position.x > fox.x + fox.width) {
                    island.activateActivity(live.selected, false);
                    return;
                }
                if (!island.busy && live.current === "weather" && live.hasWeather
                        && !island.showingLyrics && point.position.x > fox.x + fox.width) {
                    island.pane = "weather";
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
            objectName: "islandClock"
            text: island.timeText
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
            color: island.online ? Tokens.text : Tokens.muted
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
            fullscreen: !!island.media?.coreLink?.ready
                && !!island.media.coreLink.desktop?.perches?.[island.outputName]?.fullscreen
            anchors.verticalCenter: parent.verticalCenter
            x: island.clockOnly ? parent.width - width - 10 : (parent.width - width) / 2
            media: island.media
            lookActive: island.expanded && hover.hovered
            lookPosition: mapFromItem(island, hover.point.position.x, hover.point.position.y)
        }
        Repeater {
            model: island.clockOnly ? [] : [-1, 1]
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
            id: activity
            objectName: "islandActivity"
            visible: island.showingActivity && opacity > 0
            opacity: (live.compact ? live.reveal : 1) * (1 - island.lyricReveal) * Math.max(0, 1 - 2 * island.progress)
            anchors.right: parent.right
            readonly property int padding: Math.max(10, Math.min(18, (clockLabel.width - 98) / 2))
            anchors.rightMargin: padding
            width: Math.max(0, clockLabel.width - 2 * padding)
            height: parent.height
            Accessible.name: live.title + " " + live.detail + " " + live.value
            readonly property bool recording: live.selected === "record"
            readonly property int inset: recording ? (width >= 110 ? 16 : 12) : island.generating && width >= 92 ? 24 : 0
            readonly property int offset: live.step ? 4 : 0
            Rectangle {
                visible: activity.recording
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: width
                radius: width / 2
                color: Tokens.warning
            }
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                visible: island.generating && activity.inset > 0
                kind: "code"
                ink: Tokens.accent
                size: 15
            }
            Text {
                objectName: "activityPhase"
                x: activity.inset
                width: Math.max(0, parent.width - x - count.width - (count.width ? (parent.width >= 110 ? 10 : 5) : 0))
                height: parent.height - activity.offset
                text: activity.recording && width < 40 ? "" : live.label
                textFormat: Text.PlainText
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.label
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 11
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: count.width || x ? Text.AlignLeft : Text.AlignHCenter
                color: island.needsDecision ? Tokens.accent : Tokens.text
            }
            Text {
                id: count
                objectName: "activityValue"
                anchors.right: parent.right
                height: parent.height - activity.offset
                width: Math.min(implicitWidth, Math.max(0, parent.width - activity.inset))
                text: live.value
                font.family: Tokens.numberFont
                font.features: ({"tnum": 1})
                font.pixelSize: Tokens.label
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                color: Tokens.accent
            }
            UpdateProgress {
                visible: !!live.step
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                width: parent.width
                height: 2
                step: live.step
                reducedMotion: island.reducedMotion
            }
        }
        MarqueeText {
            objectName: "compactInfo"
            readonly property bool forecast: !island.busy && live.current === "weather" && live.hasWeather
            opacity: (live.compact ? live.reveal : 1) * (1 - island.lyricReveal) * (island.showingActivity ? Math.max(0, 2 * island.progress - 1) : 1)
            visible: opacity > 0 && !island.clockOnly && !stopRecording.visible && (!island.busy || !live.settings?.hidden?.includes("date") || !island.online || !!island.errorMessage)
            font.pixelSize: island.errorMessage || forecast ? Tokens.body : island.captionSize
            centered: true
            anchors.right: parent.right
            anchors.rightMargin: 10
            height: parent.height
            width: Math.max(0, clockLabel.width - 20)
            ink: island.errorMessage ? Tokens.warning : Tokens.muted
            text: island.errorMessage || (!island.online ? Tr.t("dynamicIsland.noConnection")
                : forecast ? island.weather.temperature + "°" + (island.weather.summary ? " · " + island.weather.summary : "")
                : live.current === "track" && !island.busy ? island.heldTitle
                : Qt.locale(Tr.localeName).toString(island.now, ({"short":"dd MMM","weekday":"ddd, d MMM","numeric":"dd.MM","iso":"yyyy-MM-dd"})[Tokens.prefs.date_format] ?? "dd MMM"))
        }
        ActionButton {
            id: stopRecording
            objectName: "islandStopRecording"
            visible: island.expanded && !!island.recorder?.recording && !!live.settings?.hidden?.includes("record")
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            height: Math.min(28, parent.height)
            text: Tr.t("common.stopRecording")
            leadingGlyph: "record"
            onClicked: island.recorder.stop()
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
    Item {
        // Keep the player at its final size. The expanding island reveals it
        // without briefly switching to the narrow layout and back.
        id: viewport
        visible: opacity > 0
        clip: true
        opacity: Math.max(0, (island.progress - 0.72) / 0.28)
        scale: island.reducedMotion ? 1 : Math.min(0.94 + 0.06 * opacity, island.width / island.openWidth)
        transformOrigin: island.atTop ? Item.Top : Item.Bottom
        enabled: island.expanded && island.progress === 1
        width: Math.max(0, island.openWidth - 36)
        height: Math.max(0, island.height - Tokens.islandHeight - 24)
        x: (island.width - width) / 2
        y: island.atTop ? Tokens.islandHeight + 4 : 20
        Loader {
            id: dashboard
            active: island.busy && !island.launcherView && !island.assistantView
            readonly property bool music: island.pane === "yandex"
            anchors.horizontalCenter: parent.horizontalCenter
            width: music ? Math.max(0, island.musicWidth - 36) : viewport.width
            height: music ? Math.max(0, island.musicHeight - Tokens.islandHeight - 24) : viewport.height
            sourceComponent: island.pane === "tasks" ? tasksPage : music ? yandexPage : island.pane === "weather" ? weatherPage : island.pane === "shelf" ? shelfPage : homePage
            onLoaded: if (island.progress === 1 && !island.reducedMotion) fadeIn.restart()
            NumberAnimation {
                id: fadeIn
                target: dashboard.item
                property: "opacity"
                from: 0
                to: 1
                duration: dashboard.music ? Tokens.islandMotion : Tokens.islandFade
                easing.type: dashboard.music ? Easing.InOutQuad : Easing.OutQuad
            }
        }
    }
    Component {
        id: tasksPage
        TaskPane {
            notifications: island.notifications
            entries: live.tasks
            reducedMotion: island.reducedMotion
            onBack: island.pane = "home"
        }
    }
    Component {
        id: homePage
        IslandDashboard {
            activities: live
            reducedMotion: island.reducedMotion
            onActivateActivity: key => island.activateActivity(key, true)
            calendarService: island.calendarService
            media: island.media
            now: island.now
            weather: island.weather
            onShowYandex: island.pane = "yandex"
            onShowWeather: {
                if (island.weather.city) island.pane = "weather";
                else island.configureClock(Tr.t("common.weather"));
            }
            onConnectCalendar: island.configureClock(Tr.t("common.calendarCaldav"))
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
            onChooseCity: island.configureClock(Tr.t("common.weather"))
            onBack: island.pane = "home"
        }
    }
    Component {
        id: shelfPage
        ShelfPane {
            shelf: island.shelf
            receiving: incoming.containsDrag
            executable: island.media?.coreLink?.executable || "hoshira"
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
