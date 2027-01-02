pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "layout"
import "layout/PanelLayout.js" as Panels
import "settings"
import "design"
import "design/Tone.js" as Tone
import "services"
import "services/audio"
import "services/island"

ShellRoot {
    id: shell
    Binding { target: AudioHistory; property: "executable"; value: core.executable }
    Binding { target: AudioHistory; property: "suspended"; value: sessionLock.secured }
    DesktopTools {id: deskTools; status:statusService; link:core;activeOutput:shell.activeOutput;timeSource:clock;weather:weatherService;media:sharedMedia}
    WeatherService { id: weatherService; city: core.preferences.weather_city ?? "" }
    FileShelf { id: fileShelf }
    readonly property string activeOutput: core.desktop?.workspaces?.find(w => w.focused)?.output ?? Quickshell.screens[0]?.name ?? ""
    readonly property string primaryOutput: Quickshell.screens.find(s => s.name === core.preferences.primary_output)?.name ?? activeOutput
    Cosmos {
        id: cosmos
        connected: core.connected
        snapshot: core.ready
        desktop: !!core.desktop
        surfaces: active ? outputs.instances : []
        blocked: sessionLock.locking || polkit.pending || core.needsUpdate || !!core.errorMessage
    }
    DevReload {}
    IpcHandler {
        target: "hoshiraSession"
        function ready(): string {
            return core.ready && !core.needsUpdate && core.desktop ? core.revision : "";
        }
    }
    SessionLock { id: sessionLock; link: core }
    WindowSwitcher {
        id: switcher
        link: core
        activeOutput: shell.activeOutput
        blocked: sessionLock.locking || polkit.pending
    }
    SwitcherOverlay { controller: switcher }
    IdleService { link: core; awake: statusService.awake; secured: sessionLock.secured }
    PolkitService { id: polkit; displayName: shell.activeOutput; locked: sessionLock.locking }
    Binding { target: core.naomiChat; property: "secured"; value: sessionLock.locking || polkit.pending }
    Binding {
        target: core.naomiChat
        property: "canReact"
        value: naomi.animate && naomi.interactive
    }
    Binding { target: core.naomiChat; property: "onDesktop"; value: naomi.visible && naomi.entered }
    NaomiDialogue { chat: core.naomiChat; display: naomi.visual; headBounds: naomi.headBounds }
    NaomiHistory { chat: core.naomiChat }
    NaomiOverlay {
        id: naomi
        panels: outputs.instances.find(o => o?.displayName === naomi.visual?.name)?.naomiPanels ?? []
        desktopReady: !cosmos.active
        link: core
        chat: core.naomiChat
        quiet: inbox.quiet || (core.gameQuiet && core.gameOn(pinned))
        preferences: core.preferences
        musicPlaying: sharedMedia.playing || !!sharedMedia.activeExternal
        paused: !core.ready || core.conceals("naomi", pinned) || sessionLock.locking || polkit.pending
        animate: !Tokens.userReducedMotion && !(core.gamePauseMotion && core.gameOn(pinned))
    }
    CursorMotion {
        id: cursorMotion
        enabled: core.ready && !core.magnifierActive && (core.preferences.cursor_motion_blur ?? true)
            && !sessionLock.locking && !polkit.pending && !Tokens.reducedMotion
    }
    Variants {
        model: Quickshell.screens
        CursorTrail {
            motion: cursorMotion
            paused: core.gamePauseMotion && core.gameOn(modelData.name)
        }
    }
    LoginSync { link: core; output: shell.primaryOutput }
    SettingsWindow { link: core; indicators: statusService; assistant: assistantService }
    Binding {
        target: Tokens
        property: "gamePauseMotion"
        value: core.gamePauseMotion && (!core.gameLocal || Quickshell.screens.every(s => core.gameOn(s.name)))
    }
    Binding {
        target: Tokens
        property: "wallpaperLuma"
        value: core.preferences.theme_mode === "wallpaper"
            ? Tone.average(core.luminanceMaps[shell.primaryOutput], 0, 0, 1, 1) : -1
    }
    Binding { target: Tokens; property: "overviewActive"; value: !!core.desktop?.overview }
    Binding { target: Tokens; property: "minuteOfDay"; value: clock.date.getHours()*60 + clock.date.getMinutes() }
    Binding { target: Tokens; property: "nativeGlass"; value: core.umbriel && core.liquidReady }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    Binding {
        target: Tokens
        property: "fonts"
        value: core.fonts
    }
    Binding {
        target: Tokens
        property: "surfaceOpacity"
        value: core.surfaceOpacity
    }
    CoreLink {
        id: core
    }
    ClockSource {
        id: clock
        showSeconds: core.showSeconds
        widgetSeconds: deskTools.previewSeconds || Quickshell.screens.some(s =>
            (core.preferences.widgets?.[s.name] ?? []).some(w => !w.hidden && w.kind==="clock" && w.show_seconds))
        twelveHour: !!core.preferences.clock_12h
    }
    Notices {
        id: inbox
        bannerOutput: notificationOverlay.destination.output ?? ""
        islandAvailable: appLauncher.outputs.some(s => {
            if (core.gameQuiet && core.gameOn(s.name)) return false;
            if (core.panelMode !== "line") return true;
            const zones = core.lineLayouts[s.name] ?? core.lineLayouts["*"] ?? Panels.lineDefault();
            return Object.values(zones).some(items => items.includes("activities"))
                && !core.conceals("notifications", s.name);
        })
        link: core
    }
    StatusService {
        id: statusService
        notices: inbox
        media: sharedMedia
        keyboard: core.desktop?.keyboard ?? ""
    }
    NotificationOverlay {
        id: notificationOverlay
        notices: inbox
        activeOutput: shell.activeOutput
        primaryOutput: shell.primaryOutput
    }
    KeyboardOverlay {
        blocked: sessionLock.locking || polkit.pending
        displayName: shell.activeOutput
        service: statusService
    }
    TrayService {
        id: systemTray
        hidden: core.preferences.hidden_tray ?? []
    }
    readonly property var activeLayouts: core.panelMode === "line" ? core.lineLayouts : core.layouts
    LauncherService {
        id: appLauncher
        link: core
        layouts: shell.activeLayouts
    }
    AiUsageService {
        id: sharedUsage
        enabled: core.preferences.ai_usage_enabled ?? true
        chatgptEnabled: core.preferences.ai_chatgpt ?? true
        openrouterEnabled: core.preferences.ai_openrouter ?? true
        minutes: core.aiUsageMinutes
        executable: core.executable
        badgeVisible: core.ready && core.aiUsagePercent && !sessionLock.locking && Quickshell.screens.some(s =>
            Object.values(shell.activeLayouts[s.name] ?? shell.activeLayouts["*"] ?? {}).some(items => items.includes("ai_usage")))
    }
    AssistantService {
        id: assistantService
        launcher: appLauncher
        executable: core.executable
    }
    IslandMedia {
        coreLink: core
        id: sharedMedia
        motionActive: active && (!core.gamePauseMotion || appLauncher.outputs.some(s => !core.gameOn(s.name)))
        active: Quickshell.screens.some(s => Object.values(shell.activeLayouts[s.name] ?? shell.activeLayouts["*"] ?? {top_center: ["island"]}).some(items => items.includes("island") || items.includes("player")))
    }
    Variants {
        id: outputs
        model: Quickshell.screens
        Scope {
            id: output
            required property var modelData
            readonly property var naomiPanels: [topPanel, bottomPanel]
            readonly property string displayName: modelData?.name ?? ""
            readonly property var layout: core.panelMode === "line"
                ? Panels.withDock(core.lineLayouts[displayName] ?? core.lineLayouts["*"] ?? Panels.lineDefault(), dynamicLayout)
                : dynamicLayout
            readonly property var dynamicLayout: core.layouts[displayName] ?? core.layouts["*"] ?? ({
                    top_center: ["island"]
                })
            readonly property var spaces: core.spaces.filter(w => w.output === displayName).sort((a, b) => a.index - b.index)
            readonly property var tasks: core.windows.filter(w => localIds.has(w.workspace))
            readonly property var localIds: new Set(spaces.filter(s => !core.preferences.current_workspace_only || s.active).map(s => s.id))
            readonly property bool backdropReady: backdrop.backdropReady
                && (!topPanel.visible || topFrame.presented)
                && (!bottomPanel.visible || bottomFrame.presented)
            component FirstFrame: Connections {
                required property var panel
                required property bool watching
                property bool presented: false
                target: watching && !presented ? panel.contentItem.Window.window : null
                function onFrameSwapped(): void { presented = true; }
            }
            FirstFrame { id: topFrame; panel: topPanel; watching: cosmos.active }
            FirstFrame { id: bottomFrame; panel: bottomPanel; watching: cosmos.active }
            DesktopWindow {
                id: backdrop
                lensHost: widgetSurface.nativeLens ? widgetSurface.contentItem : null
                starting: cosmos.active
                link: core
                tools: deskTools
                primary: output.displayName === shell.primaryOutput
                display: output.modelData
                wallpaper: core.wallpapers[output.displayName] ?? core.wallpapers["*"] ?? ""
                blurRadius: core.desktop?.overview ? core.overviewBlur : 0
            }
            WidgetWindow {
                id: widgetSurface
                showBoard: backdrop.showBoard
                display: output.modelData
                board: backdrop.board
                tools: deskTools
            }
            EdgePanel {
                id: topPanel
                top: true
                display: output.modelData
                layout: output.layout
                spaces: output.spaces
                tasks: output.tasks
                link: core
                recorder: deskTools.captureService
                timeText: clock.formatted
                now: clock.date
                islandMedia: sharedMedia
                weather: weatherService
                shelf: fileShelf
                launcher: appLauncher
                assistant: assistantService
                usage: sharedUsage
                tray: systemTray
                indicators: statusService
            }
            EdgePanel {
                id: bottomPanel
                top: false
                display: output.modelData
                layout: output.layout
                spaces: output.spaces
                tasks: output.tasks
                link: core
                recorder: deskTools.captureService
                timeText: clock.formatted
                now: clock.date
                islandMedia: sharedMedia
                weather: weatherService
                shelf: fileShelf
                launcher: appLauncher
                assistant: assistantService
                usage: sharedUsage
                tray: systemTray
                indicators: statusService
            }
        }
    }
}
