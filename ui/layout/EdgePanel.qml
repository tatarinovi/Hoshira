pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import "../design"
import "../services"
import "../services/island"
import "../modules"
import "../modules/island"
import "PanelLayout.js" as Layout
import "../settings/Navigation.js" as Nav

// Wayland provides the concrete type at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: panel
    required property bool top
    required property var display
    // The output may disappear before Quickshell destroys this delegate.
    readonly property string displayName: display?.name ?? ""
    readonly property int displayHeight: display?.height ?? barHeight
    required property var layout
    required property var spaces
    required property var tasks
    required property LauncherService launcher
    property AssistantService assistant: null
    readonly property bool assistantOnOutput: !!display && assistant?.output === displayName
    readonly property bool line: top && link.panelMode === "line"
    readonly property bool asking: (hasIsland || line) && assistantOnOutput
    onAssistantOnOutputChanged: if (assistantOnOutput && trayMenu) trayMenu.close()
    readonly property bool launcherOnOutput: !!display && launcher.output === displayName
    readonly property bool searching: (hasIsland || line) && launcherOnOutput
    required property TrayService tray
    required property StatusService indicators
    required property AiUsageService usage
    required property CoreLink link
    required property IslandMedia islandMedia
    required property WeatherService weather
    required property FileShelf shelf
    property CaptureService recorder: null
    required property string timeText
    required property date now
    readonly property string edge: top ? "top_" : "bottom_"
    readonly property var modulesByZone: Layout.withGame(Layout.expand(layout, link.preferences),
        link.gameOn(displayName))
    readonly property var enabledModules: Object.values(modulesByZone).reduce((all, names) => all.concat(names), [])
    readonly property bool detachedNotices: indicators.notices.own && enabledModules.includes("notifications")
    readonly property bool eventsEnabled: line && enabledModules.includes("activities")
    LiveActivities {
        id: lineLive
        readonly property bool allowTasks: panel.eventsEnabled && !quiet && panel.indicators.notices.canShowProgress
            && !panel.link.conceals("notifications", panel.displayName)
        recorder: panel.eventsEnabled ? panel.recorder : null
        assistant: panel.eventsEnabled ? panel.assistant : null
        update: panel.eventsEnabled ? panel.link.updates.progress : null
        kitty: allowTasks ? panel.indicators.notices.kitty : null
        tasks: allowTasks ? panel.indicators.notices.tasks.concat(panel.link.progressTasks) : []
        quiet: !panel.eventsEnabled || !panel.link.ready || panel.link.needsUpdate || !!panel.link.errorMessage
            || (panel.link.gameQuiet && panel.link.gameOn(panel.displayName))
        compact: false
        hasWeather: false
        hasTrack: false
    }
    readonly property var statusRows: {
        const rows = {};
        for (const row of indicators.rows) {
            const key = row.icon === "charge" ? "battery" : row.icon;
            if (!Layout.icons.includes(key) || (key === "bell" && indicators.notices.own)
                || (key === "mic" && !indicators.media.microphoneUsers.length)) continue;
            if (!rows[key]) rows[key] = row;
        }
        if (line && recorder?.recording && !lineLive.keys.includes("record"))
            rows.monitor = {icon:"monitor", title:Tr.t("common.recordingActive"), shortText:recorder.timerText,
                            value:Tr.t("common.stopRecording"), localRecording:true};
        return rows;
    }
    readonly property var slots: (line ? ["left", "midleft", "center", "midright", "right"]
        : ["left", "center", "right"]).map(side => (modulesByZone[edge + side] ?? []).filter(name => {
        switch (name) {
        case "activities": return lineLive.keys.length > 0;
        case "workspaces": return spaces.length > 0;
        case "tasks": return tasks.length > 0;
        case "tray": return tray.items.length > 0;
        case "notifications": return detachedNotices;
        case "keyboard": return !!panel.indicators.keyboard;
        case "ai_usage": return panel.usage.active;
        default: return !Layout.icons.includes(name) || !!panel.statusRows[name];
        }
    }))
    readonly property var statusWidths: {
        const widths = {};
        for (let i = 0; i < statusSlots.count; ++i) {
            const slot = statusSlots.itemAt(i) as ModuleSlot;
            if (slot) widths[slot.name] = slot.natural;
        }
        return widths;
    }
    readonly property int clockIndex: slots.findIndex(names => names.includes("island"))
    readonly property bool hasIsland: clockIndex >= 0
    readonly property var plan: Layout.plan(slots, bar.width, Object.assign({}, statusWidths, {
        weather: weatherSlot.natural, activities: eventsSlot.natural,
        start: 44, clock: clockSlot.natural, player: playerSlot.natural,
        workspaces: desktops.natural, tasks: windows.natural, tray: trayLoader.natural,
        keyboard: language.natural, ai_usage: usageSlot.natural, game: Tokens.glyph + 4, control: Tokens.itemHeight, notifications: notices.natural, island: island?.naturalWidth ?? 352
    }), Tokens.gap, capsules ? Tokens.gap : 0, Tokens.itemHeight, islandMedia.controlsVisible ? transport.implicitWidth : 0, line ? Tokens.gap : Tokens.edgeGap)
    readonly property var placement: Layout.place(plan, island?.closedWidth ?? 0)
    function covered(bounds: var): bool {
        return !line && opening && !!bounds && bounds.x < islandLoader.x + islandLoader.width + plan.separation
            && bounds.x + bounds.width + plan.separation > islandLoader.x;
    }
    readonly property int attachment: Tokens.edgeAttached && capsules ? (top ? 1 : -1) : 0
    readonly property bool capsules: !line && link.panelStyle !== "solid"
    readonly property int barHeight: line ? Tokens.lineHeight : hasIsland || capsules ? Tokens.islandHeight + 2 * Tokens.edgeGap : Tokens.panelHeight
    readonly property int maxHeight: Math.min(displayHeight - 2 * Tokens.edgeGap,
        island?.assistantView ? Math.max(416,Math.min(612,Math.round(displayHeight*0.48)))
        : island?.launcherView ? 422 : Math.max(476, island?.homeView?.preferredHeight ?? 0))
    readonly property var island: islandLoader.item
    readonly property var trayMenu: linePopup.visible ? linePopup : limits.visible ? limits : languages.visible ? languages : inbox.visible ? inbox : center.visible ? center : (trayLoader.item as TrayStrip)?.currentMenu ?? null
    // Compute the contact area from the actual trigger (including tray tiles)
    // instead of assuming that a popup always belongs to the right-hand zone.
    Binding {
        target: panel.trayMenu ?? null
        property: "anchorPill"
        when: Tokens.edgeAttached && !!panel.trayMenu
        value: {
            const button = panel.trayMenu?.parent;
            if (!button || !Tokens.edgeAttached) return null;
            if (!panel.capsules) return { x: 0, width: bar.width };
            const centerX = button.mapToItem(bar, button.width / 2, 0).x;
            return panel.placement.pills.find(p => p.x <= centerX && centerX <= p.x + p.width) ?? null;
        }
    }
    function contactFor(zone: var): vector4d {
        const menu = trayMenu;
        if (!Tokens.edgeAttached || !menu?.contactWidth || (capsules && menu.anchorPill !== zone))
            return Qt.vector4d(0,0,0,0);
        return Qt.vector4d(menu.contactX - (zone?.x ?? 0), menu.contactWidth,
                           (top ? -1 : 1) * menu.bridge/2, menu.opacity);
    }
    readonly property bool modalOpen: searching || asking || !!trayMenu
    onLineChanged: if (trayMenu) trayMenu.close()
    onLauncherOnOutputChanged: if (launcherOnOutput && trayMenu)
        trayMenu.close()
    readonly property bool opening: island?.busy ?? false

    screen: display
    anchors {
        top: panel.top
        bottom: !panel.top
        left: true
        right: true
    }
    // Layer-shell namespaces are read only at map time. Keep the panel instance
    // and its state while remapping just this surface after an explicit switch.
    property bool remapping: false
    property string panelNamespace: "quickshell"
    readonly property bool nativeLens: Tokens.liquidGlass
    WlrLayershell.namespace: panelNamespace
    onNativeLensChanged: {
        remapping = true;
        panelNamespace = nativeLens ? "hoshira-liquid-panel" : "quickshell";
        Qt.callLater(() => panel.remapping = false);
    }
    visible: !remapping && !!display && (line || slots.some(names => names.length))
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: barHeight
    // Only paint extends along the side wall. Keep exclusiveZone unchanged.
    implicitHeight: modalOpen ? displayHeight : opening ? maxHeight + 2 * Tokens.edgeGap
        : barHeight + (attachment ? Math.ceil(Tokens.edgeReach) : 0)
    color: "transparent"
    GlassWallpaper {
        id: lensSource
        visible: false
        enabledSource: !Tokens.expressive && Tokens.glassMaterial === "lens"
        path: panel.link.wallpapers[panel.displayName] ?? panel.link.wallpapers["*"] ?? ""
        width: panel.width
        height: panel.displayHeight
    }
    WlrLayershell.keyboardFocus: (modalOpen || !!island?.shelfKeyboard) ? WlrKeyboardFocus.Exclusive : opening ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // Wayland blur must cover the curved contact as well. Reuse scanlines
    // across width changes and keep empty or hidden panels out of the mask.
    component AttachmentMask: Region {
        id: contactMask
        required property real reach
        required property bool above
        readonly property int rows: width > 0 ? Math.round(reach) : 0
        readonly property Component line: Component {
            Region {
                required property int row
                readonly property int extra: Math.round(contactMask.rows - Math.sqrt(Math.max(0,
                    contactMask.rows ** 2 - (contactMask.rows - row - .5) ** 2)))
                x: contactMask.x - extra
                y: contactMask.y + (contactMask.above ? row : contactMask.height - 1 - row)
                width: row < contactMask.rows && extra > 0 ? contactMask.width + 2 * extra : 0
                height: 1
            }
        }
        function prepare(): void {
            for (let i = regions.length; i < rows; ++i)
                regions.push(line.createObject(contactMask, {row:i}));
        }
        onRowsChanged: if (line) prepare()
        Component.onCompleted: prepare()
    }
    // Vertical counterpart of the contact mask. Only the footprint of the
    // curved corner is added, leaving the rest of the extra rows click-through.
    component WallMask: Region {
        id: wall
        required property bool left
        required property Region pill
        x: left ? pill.x : pill.x + pill.width - width
        y: pill.y
        height: pill.height
        width: panel.attachment && (left ? pill.x <= 0 : pill.x + pill.width >= panel.width)
            ? Math.min(Math.ceil(pill.width / 2), pill.radius) : 0
        readonly property int rows: width > 0 ? Math.min(width, Math.round(Tokens.edgeReach)) : 0
        readonly property Component band: Component {
            Region {
                required property int row
                width: row < wall.rows ? Math.round(wall.rows - Math.sqrt(Math.max(0,
                    wall.rows ** 2 - (wall.rows - row - .5) ** 2))) : 0
                height: 1
                x: wall.left ? wall.x : wall.x + wall.width - width
                y: panel.top ? wall.y + wall.height + row : wall.y - 1 - row
            }
        }
        function prepare(): void {
            for (let i = regions.length; i < rows; ++i)
                regions.push(band.createObject(wall, {row:i}));
        }
        onRowsChanged: if (band) prepare()
        Component.onCompleted: prepare()
    }
    component PillMask: Region {
        id: capsuleMask
        WallMask { left: true; pill: capsuleMask }
        WallMask { left: false; pill: capsuleMask }
        radius: Math.min(Tokens.islandHeight / 2, Tokens.corner(Tokens.islandHeight / 2))
        height: Tokens.islandHeight
        AttachmentMask {
            reach: Tokens.edgeReach
            above: panel.top
            x: capsuleMask.x
            y: capsuleMask.y + (panel.top ? 0 : Math.floor(capsuleMask.height / 2))
            width: panel.attachment ? capsuleMask.width : 0
            height: Math.ceil(capsuleMask.height / 2)
        }
    }
    component ZoneMask: PillMask {
        required property int index
        readonly property var zone: panel.placement.pills[index]
        x: Math.round(zone?.x ?? 0)
        y: Math.round(bar.y + (bar.height - Tokens.islandHeight) / 2)
        width: panel.covered(zone) ? 0 : Math.round(zone?.width ?? 0)
    }
    // Only the input mask expands to catch clicks outside modal content.
    mask: modalOpen ? fullInput : panelInput
    readonly property Region panelInput: Region {
        regions: [panel.glassRegion, panel.islandInput, panel.attachedInput]
    }
    readonly property Region attachedInput: Region {
        x: Math.round(islandLoader.x)
        y: Math.round(islandLoader.y + (panel.top ? 0 : islandLoader.height - height))
        width: panel.attachment && panel.hasIsland ? Math.round(islandLoader.width) : 0
        height: Math.ceil(islandLoader.height / 2)
    }
    readonly property Region islandInput: IslandRegion {
        surface: islandLoader
        corner: panel.island?.radius ?? 0
    }
    readonly property Region fullInput: Region {
        width: Math.round(bar.width)
        height: Math.round(dismiss.height)
    }
    // The same geometry also drives input. Preserve it while the opaque
    // style releases its Wayland blur request.
    BackgroundEffect.blurRegion: Tokens.expressive ? null : panel.nativeLens ? panel.panelInput : panel.glassRegion
    readonly property Region glassRegion: Region {
        y: Math.round(bar.y)
        width: panel.capsules ? 0 : Math.round(bar.width)
        height: panel.barHeight
        Region {
            id: popupMask
            // Bind the composited bounds, not a local background rectangle.
            readonly property var menu: panel.trayMenu
            readonly property Item surface: menu?.surface ?? null
            readonly property bool painted: !!surface && surface.visible && menu.blurVisible
            x: painted ? Math.round(surface.x) : 0
            y: painted ? Math.round(surface.y) : 0
            width: painted ? Math.round(surface.width) : 0
            height: painted ? Math.round(surface.height) : 0
            radius: Tokens.radius
            // Two facing curves span the gap between popup and anchor.
            AttachmentMask {
                id: stem
                above: true
                reach: height/2
                height: popupMask.painted ? Math.round(popupMask.menu?.bridge ?? 0) : 0
                width: height > 0 ? Math.max(0, Math.round(popupMask.menu?.contactWidth ?? 0) - height) : 0
                x: Math.round((popupMask.menu?.contactX ?? 0) + reach)
                y: popupMask.y + (panel.top ? -height : popupMask.height)
            }
            AttachmentMask {
                above: false
                reach: stem.reach
                x: stem.x; y: stem.y; width: stem.width; height: stem.height
            }
        }
        ZoneMask {
            index: 0
        }
        ZoneMask {
            index: 1
        }
        ZoneMask {
            index: 2
        }
        ZoneMask { index: 3 }
        PillMask {
            x: Math.round(lyricClock.x)
            y: Math.round(lyricClock.y)
            width: lyricClock.visible ? Math.round(lyricClock.width) : 0
        }
        PillMask {
            x: Math.round(transport.x)
            y: Math.round(transport.y)
            width: transport.visible ? Math.round(transport.width) : 0
        }
    }
    Shortcut {
        sequence: "Escape"
        enabled: panel.opening && !panel.trayMenu && !panel.island?.assistantModal
        onActivated: panel.asking ? panel.assistant.close() : panel.searching ? panel.launcher.close() : panel.island.navigateBack()
    }
    MouseArea {
        id: dismiss
        anchors.fill: parent
        enabled: panel.searching || panel.asking
        onClicked: event => {
            const point = islandLoader.mapFromItem(dismiss, event.x, event.y);
            if (!islandLoader.contains(point))
                panel.asking ? panel.assistant.close() : panel.launcher.close();
        }
    }
    Rectangle {
        id: bar
        width: parent.width
        height: panel.barHeight
        y: panel.top ? 0 : parent.height - height
        color: "transparent"
        Glass {
            anchors.fill: parent
            wallpaper: lensSource
            offset: Qt.point(0, panel.top ? 0 : panel.displayHeight - height)
            visible: !panel.capsules
            contact: panel.contactFor(null)
            radius: 0
            border.width: 0
        }
        Repeater {
            model: 4
            delegate: Glass {
                required property int index
                joinedEdge: panel.attachment
                touchesLeft: x <= 0
                touchesRight: x + width >= bar.width
                contact: panel.contactFor(bounds)
                wallpaper: lensSource
                offset: Qt.point(x, panel.top ? y : panel.displayHeight - bar.height + y)
                readonly property var bounds: panel.placement.pills[index]
                visible: panel.capsules && !!bounds && !panel.covered(bounds)
                x: bounds?.x ?? 0
                width: bounds?.width ?? 0
                height: Tokens.islandHeight
                radius: Math.min(height / 2, Tokens.corner(height / 2))
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        ModuleSlot {
            id: startSlot
            name: "start"
            sourceComponent: LineButton {
                objectName: "lineStartButton"
                start: true
                active: linePopup.visible && linePopup.parent === startSlot
                onClicked: linePopup.showPage(startSlot, "start")
            }
        }
        ModuleSlot {
            id: clockSlot
            name: "clock"
            sourceComponent: LineButton {
                objectName: "lineClockButton"
                timeText: panel.timeText
                now: panel.now
                active: linePopup.visible && linePopup.parent === clockSlot
                onClicked: linePopup.showPage(clockSlot, "clock")
            }
        }
        ModuleSlot {
            id: weatherSlot
            name: "weather"
            sourceComponent: LineWeather {
                weather: panel.weather
                active: linePopup.visible && linePopup.parent === weatherSlot
                onClicked: linePopup.showPage(weatherSlot, "weather")
            }
        }
        ModuleSlot {
            id: eventsSlot
            name: "activities"
            sourceComponent: LineActivities {
                live: lineLive
                active: linePopup.visible && linePopup.parent === eventsSlot
                onClicked: linePopup.showPage(eventsSlot, "activities")
            }
        }
        ModuleSlot {
            id: playerSlot
            name: "player"
            sourceComponent: LinePlayer {
                media: panel.islandMedia
                active: linePopup.visible && linePopup.parent === playerSlot
                onOpenRequested: linePopup.showPage(playerSlot, "player")
            }
        }
        ModuleSlot {
            id: desktops
            name: "workspaces"
            sourceComponent: DesktopStrip {
                launcher: panel.launcher
                kind: "workspace"
                entries: panel.spaces
                onActivate: id => panel.link.focus(kind, id)
            }
        }
        ModuleSlot {
            id: windows
            name: "tasks"
            sourceComponent: DesktopStrip {
                launcher: panel.launcher
                kind: "window"
                entries: panel.tasks
                onActivate: id => panel.link.focus(kind, id)
            }
        }
        ModuleSlot {
            id: trayLoader
            name: "tray"
            sourceComponent: TrayStrip {
                wallpaper: lensSource
                service: panel.tray
                outputName: panel.displayName
                atTop: panel.top
            }
        }
        ModuleSlot {
            id: language
            name: "keyboard"
            sourceComponent: ActionButton {
                text: panel.indicators.layoutLabel(panel.indicators.keyboard)
                id: keyButton
                leftPadding: 4
                rightPadding: 4
                implicitWidth: Math.max(Tokens.itemHeight, Math.ceil(contentItem.implicitWidth) + 12)
                topInset: Math.max(0, (height - Tokens.itemHeight) / 2)
                bottomInset: topInset
                background: PanelState {
                    control: keyButton
                    active: languages.visible
                    container: Tokens.secondaryContainer
                    ink: active ? Tokens.secondaryContainerInk : Tokens.text
                    classicRadius: Math.min(height / 2, Tokens.corner(height / 2))
                    classicColor: keyButton.hovered || languages.visible ? Tokens.hover : "transparent"
                }
                Accessible.name: Tr.t("edgePanel.layout") + panel.indicators.keyboard
                onClicked: languages.present(language)
            }
        }
        Repeater {
            id: statusSlots
            model: Layout.icons
            ModuleSlot {
                id: statusSlot
                required property string modelData
                name: modelData
                sourceComponent: StatusButton {
                    service: panel.indicators
                    row: panel.statusRows[statusSlot.name]
                    onStopRecording: if (panel.line && panel.recorder?.recording) panel.recorder.stop()
                    currentPage: center.controls?.page ?? -1
                    onNavigate: page => {
                        if (page < 0) {
                            center.close();
                            inbox.present(statusSlot);
                        } else if (!center.closing && currentPage === page) {
                            center.close();
                        } else {
                            center.present(statusSlot);
                            center.controls.page = page;
                        }
                    }
                }
            }
        }
        ModuleSlot {
            id: usageSlot
            name: "ai_usage"
            sourceComponent: ActionButton {
                id: badge
                text: Tr.t("common.limits")
                readonly property string percent: panel.link.aiUsagePercent ? panel.usage.percent : ""
                Accessible.name: text + (percent ? Tr.t("edgePanel.chatgptRemaining") + percent : "")
                implicitWidth: Math.max(Tokens.itemHeight, contentItem.implicitWidth + 14)
                topInset: Math.max(0, (height - Tokens.itemHeight) / 2)
                bottomInset: topInset
                leftPadding: 0
                rightPadding: 0
                contentItem: Item {
                    implicitWidth: symbol.width + (badge.percent ? 5 + value.implicitWidth : 0)
                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Glyph {
                            id: symbol
                            kind: "ai_usage"
                            ink: limits.visible ? (Tokens.expressive ? Tokens.primaryContainerInk : Tokens.accent) : Tokens.text
                            anchors.verticalCenter: parent.verticalCenter
                            size: 18
                        }
                        Text {
                            id: value
                            visible: text !== "" && badge.width >= badge.implicitWidth
                            text: badge.percent
                            anchors.verticalCenter: parent.verticalCenter
                            font.family: Tokens.numberFont
                            font.pixelSize: Tokens.label
                            font.weight: Font.Medium
                            color: symbol.ink
                        }
                    }
                }
                background: PanelState {
                    control: badge
                    active: limits.visible
                    container: Tokens.primaryContainer
                    ink: active ? Tokens.primaryContainerInk : Tokens.text
                    classicRadius: Math.min(height / 2, Tokens.corner(height / 2))
                    classicColor: badge.hovered || badge.visualFocus || limits.visible ? Tokens.hover : "transparent"
                }
                onClicked: limits.present(usageSlot)
            }
        }
        ModuleSlot {
            id: game
            name: "game"
            sourceComponent: Item {
                Accessible.role: Accessible.StaticText
                Accessible.name: Tr.t("common.gameModePrefix") + panel.link.gameStatus
                Glyph { anchors.centerIn: parent; kind: "game"; ink: Tokens.accent }
                HoverHandler { id: gameHover }
                Hint { showing: gameHover.hovered; text: parent.Accessible.name }
            }
        }
        ModuleSlot {
            id: control
            name: "control"
            sourceComponent: Item {
                PanelIcon {
                    id: centerButton
                    anchors.centerIn: parent
                    width: Tokens.itemHeight
                    height: width
                    glyph: "rules"
                    text: Tr.t("common.centerControls")
                    onClicked: {
                        if (center.visible && !center.closing && center.controls?.page === 0) {
                            center.close();
                        } else {
                            center.present(control);
                            center.controls.page = 0;
                        }
                    }
                    background: Rectangle {
                        radius: Math.min(height / 2, Tokens.corner(height / 2))
                        border.width: Tokens.expressive && centerButton.visualFocus ? 2 : 0
                        border.color: Tokens.focusRing
                        color: Tokens.expressive ? Qt.tint(center.controls?.page === 0 ? Tokens.primaryContainer : "transparent",
                            Qt.alpha(Tokens.text, centerButton.down || centerButton.visualFocus ? .10 : centerButton.hovered ? .08 : 0))
                            : centerButton.hovered || centerButton.visualFocus || center.controls?.page === 0 ? Tokens.hover : "transparent"
                    }
                }
            }
        }
        ModuleSlot {
            id: notices
            name: "notifications"
            sourceComponent: NoticeStrip {
                service: panel.indicators.notices
                outputName: panel.displayName
            }
        }
    }
    component ModuleSlot: Loader {
        required property string name
        readonly property real natural: (item as Item)?.implicitWidth ?? 0
        readonly property var bounds: panel.placement.items[name]
        active: panel.slots.some(names => names.includes(name))
        visible: active && !panel.covered(bounds?.pill)
        x: bounds?.x ?? 0
        width: bounds?.width ?? 0
        height: panel.capsules ? Tokens.islandHeight : bar.height
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        onActiveChanged: if (!active && panel.trayMenu?.parent === this)
            panel.trayMenu.close()
    }
    LinePopup {
        id: linePopup
        objectName: "linePopup"
        parent: bar
        atTop: true
        wallpaper: lensSource
        property string section: ""
        function showPage(anchor: Item, sectionName: string): void {
            section = sectionName;
            present(anchor);
        }
        preferredWidth: section === "yandex" ? 732 : view?.implicitWidth || 380
        preferredHeight: section === "yandex" ? 440 : view?.implicitHeight || 390
        page: section === "start" ? startPage : section === "clock" ? clockPage : section === "player" ? playerPage
            : section === "weather" ? weatherPage : section === "activities" ? eventsPage : yandexPage
        onOpened: if (section === "start" || section === "clock") view?.prepare()
        Component {
            id: weatherPage
            LineWeatherPage {
                weather: panel.weather
                onDismiss: linePopup.close()
                onChooseCity: {
                    linePopup.close();
                    panel.link.openSettingField(3, Tr.t("common.weather"), -1);
                }
            }
        }
        Component {
            id: eventsPage
            LineActivitiesPage {
                live: lineLive
                notifications: panel.indicators.notices
                onDismiss: linePopup.close()
                onActivate: key => {
                    linePopup.close();
                    if (key === "assistant") panel.assistant?.returnTo(panel.displayName);
                    else if (key === "update") panel.link.openSettingField(23, "", -1);
                    else if (key === "record") panel.recorder?.stop();
                    else if (key === "kitty") lineLive.kitty?.dismiss();
                }
            }
        }
        Component {
            id: startPage
            LineStart {
                launcher: panel.launcher
                onDismiss: linePopup.close()
                onSettingsRequested: { linePopup.close(); panel.link.openSettings(); }
                onAccountRequested: { linePopup.close(); panel.link.openSettingField(Nav.account, "", -1); }
                onPowerRequested: {
                    linePopup.close();
                    center.present(startSlot);
                    if (center.controls) center.controls.page = 5;
                }
            }
        }
        Component {
            id: clockPage
            LineCalendar {
                now: panel.now
                calendarService: panel.link.visibleCalendar(panel.displayName)
                onDismiss: linePopup.close()
                onCalendarRequested: {
                    linePopup.close();
                    panel.link.openSettingField(3, Tr.t("common.calendarCaldav"), -1);
                }
            }
        }
        Component {
            id: playerPage
            LineMusic {
                media: panel.islandMedia
                onDismiss: linePopup.close()
                onYandexRequested: linePopup.section = "yandex"
            }
        }
        Component {
            id: yandexPage
            YandexPane {
                returnLabel: Tr.t("common.back")
                media: panel.islandMedia
                onBack: linePopup.section = "player"
            }
        }
    }
    PanelPopup {
        id: limits
        wallpaper: lensSource
        Connections {
            target: panel.usage
            function onActiveChanged(): void { if (!panel.usage.active) limits.close(); }
        }
        parent: bar
        atTop: panel.top
        width: Math.min(440 + 14 * Math.max(0, Tokens.delta), parent.Screen.width - 16)
        height: Math.min(64 + (panel.usage.chatgptEnabled ? 204 : 0)
            + (panel.usage.openrouterEnabled ? 150 : 0) + 10 * Math.max(0, Tokens.delta), panel.displayHeight - 112)
        contentItem: Loader {
            active: limits.visible
            sourceComponent: AiUsageView {
                service: panel.usage
                Component.onCompleted: service.openMenus++
                Component.onDestruction: if (service) service.openMenus--
                onSettings: {
                    limits.close();
                    panel.link.openSettingField(28, "", -1);
                }
            }
        }
    }
    KeyboardMenu {
        id: languages
        wallpaper: lensSource
        parent: bar
        link: panel.link
        atTop: panel.top
    }
    PanelPopup {
        id: center
        wallpaper: lensSource
        parent: bar
        // Keep sibling indicators interactive while switching between pages.
        modal: false
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
        atTop: panel.top
        readonly property var controls: centerLoader.item
        readonly property real contentLimit: panel.displayHeight - 112 - topPadding - bottomPadding
        height: Math.min(contentLimit, Math.ceil(controls?.implicitHeight ?? 0)) + topPadding + bottomPadding
        onOpened: controls?.refresh()
        contentItem: Loader {
            id: centerLoader
            active: center.visible
            sourceComponent: ControlCenter {
                maximumHeight: center.contentLimit
                service: panel.indicators
                outputName: panel.displayName
                sessionActive: center.opened
                onClosePanel: center.close()
            }
        }
    }
    PanelPopup {
        id: inbox
        wallpaper: lensSource
        height: Math.min(panel.displayHeight - 112, Math.max(240, Math.ceil((inboxLoader.item as Item)?.implicitHeight ?? 0) + topPadding + bottomPadding))
        property string trackedOutput: ""
        onVisibleChanged: {
            if (visible) trackedOutput = panel.displayName;
            if (trackedOutput) panel.indicators.notices.setCenterVisible(trackedOutput, visible);
            if (!visible) trackedOutput = "";
        }
        Component.onDestruction: if (trackedOutput) panel.indicators?.notices?.setCenterVisible(trackedOutput, false)
        parent: bar
        atTop: panel.top
        onOpened: panel.indicators.notices.markRead(panel.displayName)
        contentItem: Loader {
            id: inboxLoader
            active: inbox.visible
            sourceComponent: panel.link.conceals("notifications", panel.displayName) ? privateNotices : publicNotices
        }
        Component {
            id: privateNotices
            Text {
                text: Tr.t("edgePanel.notificationsTime")
                color: Tokens.muted
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.body
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
        Component {
            id: publicNotices
            NotificationCenter {
                notices: panel.indicators.notices
                onClosePanel: inbox.close()
            }
        }
        Connections {
            target: panel.link
            enabled: inbox.opened
            function onUnreadChanged() {
                if (panel.link.unread)
                    panel.indicators.notices.markRead(panel.displayName);
            }
        }
    }
    Connections {
        target: panel.indicators.notices
        // Only one edge on the requested monitor opens the notification view.
        enabled: panel.detachedNotices ? notices.active : panel.enabledModules.includes("control") ? control.active : panel.hasIsland || panel.line
        function onOpenCenter(screen: string): void {
            if (screen === panel.displayName)
                inbox.present(notices.active ? notices : control.active ? control : panel.line ? bar : islandLoader);
        }
    }
    Loader {
        id: islandLoader
        active: panel.hasIsland || (panel.line && (panel.searching || panel.asking))
        onActiveChanged: if (!active && panel.trayMenu?.parent === islandLoader)
            panel.trayMenu.close()
        readonly property var bounds: panel.placement.items.island
        // Reading Loader.width during item creation can re-enter x as implicit size changes.
        x: panel.line ? Math.round((bar.width - width) / 2) : !active || !item || !bounds ? Tokens.edgeGap : Math.round(Math.max(Tokens.edgeGap, Math.min(bar.width - width - Tokens.edgeGap,
            bounds.x + (bounds.width - width) / 2)))
        y: panel.line ? bar.height + Tokens.gap : panel.top ? Tokens.edgeGap : parent.height - height - Tokens.edgeGap
        sourceComponent: DynamicIsland {
            id: capsule
            packageProgress: panel.link.updates.progress
            onOpenUpdates: panel.link.openSettingField(23, "", -1)
            onOpenClockSettings: field => panel.link.openSettingField(3, field, -1)
            notifications: panel.indicators.notices
            backdrop.joinedEdge: panel.attachment
            backdrop.touchesLeft: islandLoader.x <= 0
            backdrop.touchesRight: islandLoader.x + islandLoader.width >= panel.width
            backdrop.path: lensSource.path
            backdrop.outputWidth: panel.width
            backdrop.outputHeight: panel.displayHeight
            backdrop.offsetX: islandLoader.x
            backdrop.offsetY: panel.top ? islandLoader.y : panel.displayHeight - panel.height + islandLoader.y
            calendarService: panel.link.visibleCalendar(panel.displayName)
            weather: panel.weather
            shelf: panel.shelf
            searching: panel.searching
            assistant: panel.assistant
            asking: panel.asking
            launcher: panel.launcher
            atTop: panel.top
            availableWidth: bar.width - 2 * Tokens.edgeGap
            availableHeight: panel.line ? Math.min(panel.maxHeight, panel.displayHeight - bar.height - 2 * Tokens.gap) : panel.maxHeight
            compactLimit: panel.line ? 352 : panel.plan.widths.island
            outputName: panel.displayName
            media: panel.islandMedia
            recorder: panel.recorder
            timeText: panel.timeText
            now: panel.now
            online: panel.link.ready
            errorMessage: panel.link.needsUpdate ? "hoshira rebuild" : panel.link.errorMessage
        }
    }
    // Keep the island centered. Use only a free gap beside the capsule.
    Glass {
        id: lyricClock
        wallpaper: lensSource
        offset: Qt.point(x, panel.top ? y : panel.displayHeight - panel.height + y)
        height: Tokens.islandHeight
        radius: Math.min(height / 2, Tokens.corner(height / 2))
        width: Math.ceil(lyricTime.implicitWidth) + 32
        joinedEdge: panel.attachment
        touchesLeft: x <= 0
        touchesRight: x + width >= panel.width
        y: bar.y + Tokens.edgeGap
        readonly property real destination: {
            if (panel.line || !panel.island?.showingLyrics) return -1;
            const occupied = panel.placement.pills.slice();
            if (transport.bounds) occupied.push(transport.bounds);
            const left = islandLoader.x - panel.plan.separation - width;
            const right = islandLoader.x + islandLoader.width + panel.plan.separation;
            for (const pos of [left, right]) {
                if (pos >= Tokens.edgeGap && pos + width + Tokens.edgeGap <= bar.width &&
                    occupied.every(p => pos + width + panel.plan.separation <= p.x || p.x + p.width + panel.plan.separation <= pos))
                    return pos;
            }
            return -1;
        }
        property real anchorX: 0
        onDestinationChanged: if (destination >= 0) anchorX = destination
        opacity: destination >= 0 ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Tokens.reducedMotion ? 0 : Tokens.captionMotion; easing.type: Easing.InOutCubic }
        }
        visible: opacity > 0
        x: anchorX + (Tokens.reducedMotion ? 0 : (1-opacity) * (anchorX < islandLoader.x ? 24 : -24))
        Text {
            id: lyricTime
            anchors.centerIn: parent
            text: panel.timeText
            color: Tokens.text
            font.family: Tokens.numberFont
            font.pixelSize: panel.island?.captionSize ?? 16
            font.features: ({"tnum":1})
        }
    }
    CompactMediaControls {
        id: transport
        wallpaper: lensSource
        offset: Qt.point(x, panel.top ? y : panel.displayHeight - panel.height + y)
        readonly property var bounds: panel.placement.items.transport
        showing: !!bounds && !panel.opening
        player: panel.islandMedia.player
        position: visible ? panel.islandMedia.position : 0
        // Keep the last anchor until the closing fade has finished.
        property real anchorX: 0
        onBoundsChanged: if (bounds) anchorX = bounds.x
        x: anchorX - (Tokens.reducedMotion ? 0 : (1 - reveal) * Tokens.gap)
        joinedEdge: panel.attachment
        touchesLeft: x <= 0
        touchesRight: x + width >= panel.width
        y: bar.y + Tokens.edgeGap
    }
}
