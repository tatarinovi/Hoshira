.pragma library
.import "../i18n/Tr.js" as Tr

// Indices are also used by the local settings.page IPC command.
const pages = [
    [Tr.t("common.appearance"), Tr.t("settings.fontsTransparency"), "palette", "StylePage"],
    [Tr.t("settings.panels"), Tr.t("settings.icons"), "panels", "Zones"],
    [Tr.t("common.wallpapers"), Tr.t("settings.desktopMode"), "wallpaper", "Wallpapers"],
    [Tr.t("settings.clockCalendar"), Tr.t("settings.dateWeatherCaldav"), "clock", "Modules"],
    [Tr.t("common.monitors"), Tr.t("settings.positionScreensResolutionFrequency"), "monitor", "Displays"],
    [Tr.t("common.windows"), Tr.t("settings.bordersSpacingShadowsBlur"), "window", "Geometry"],
    [Tr.t("common.shortcuts"), Tr.t("settings.shortcutsActionsConfig"), "keyboard", "Shortcuts"],
    [Tr.t("settings.effects"), Tr.t("common.backgroundBlur"), "effects", "Effects"],
    [Tr.t("display.biri"), Tr.t("settings.windowsFilters"), "biri", "Effects"],
    [Tr.t("common.notifications"), Tr.t("settings.soundsRulesApps"), "notifications", "Alerts"],
    [Tr.t("settings.tasksAndTray"), Tr.t("settings.buttonsAppsIcons"), "panels", "Applications"],
    [Tr.t("common.inputDevices"), Tr.t("settings.keyboardMouseTouchpadGestures"), "input", "InputDevices"],
    [Tr.t("common.windowRules"), Tr.t("settings.conditionsExternalAppearanceWindows"), "rules", "WindowRules"],
    [Tr.t("common.workspaces"), Tr.t("settings.orderMonitors"), "workspace", "Workspaces"],
    [Tr.t("settings.autostart"), Tr.t("settings.appsSession"), "autostart", "Autostart"],
    [Tr.t("common.account"), Tr.t("settings.profilePassword"), "account", "Account"],
    [Tr.t("settings.networkVpn"), Tr.t("settings.wireguardRawlineNgate"), "wifi", "NetworkPage"],
    [Tr.t("settings.home"), "", "home", "Home"],
    [Tr.t("settings.integrations"), Tr.t("settings.systemThemeTerminalApps"), "rules", "Integrations"],
    [Tr.t("settings.diagnostics"),Tr.t("settings.stateHoshira"),"info","Diagnostics"],
    [Tr.t("settings.animations"),Tr.t("settings.transitionsMotionWindows"),"play","MotionPage"],
    [Tr.t("settings.textAndTranslation"),Tr.t("settings.recognitionTranslationWithoutNetwork"),"shot_ocr","LanguageModels"],
    [Tr.t("settings.powerAndIdle"),Tr.t("settings.input"),"power","PowerIdle"],
    [Tr.t("settings.updates"),Tr.t("settings.hoshiraShellArchLinuxAur"),"reset","Updates"],
    [Tr.t("common.calendar"), Tr.t("settings.syncCaldav"), "calendar", "CalendarControls"],
    [Tr.t("settings.launcherAndPanel"), Tr.t("settings.historyPanel"), "search", "LaunchSettings"],
    [Tr.t("settings.tools"), Tr.t("settings.toolsDescription"), "capture", "ToolsSettings"],
    [Tr.t("common.games"), Tr.t("settings.gameModeRules"), "game", "GameSettings"],
    [Tr.t("settings.aiAndOpenCode"), Tr.t("settings.limitsModelsConnectionApi"), "ai_usage", "AiUsageSettings"],
    [Tr.t("display.openCode"), Tr.t("settings.modelActivityIsland"), "code", "OpenCodeSettings"],
    [Tr.t("settings.naomiAppearance"), Tr.t("settings.outfitWardrobe3d"), "palette", "NaomiSettings"],
    [Tr.t("common.island"), Tr.t("settings.switchShelf"), "modules", "IslandSettings"],
    [Tr.t("settings.activity"), Tr.t("settings.timeApps"), "performance", "ActivityPage"],
    [Tr.t("common.sound"), Tr.t("settings.access"), "sound", "AudioSettings"],
    [Tr.t("display.umbriel"), Tr.t("settings.overviewHotCornersAppsX11"), "modules", "UmbrielOverview"],
    [Tr.t("settings.umbrielAdvanced"), Tr.t("settings.searchConfigToml"), "settings", "UmbrielAdvanced"],
    [Tr.t("common.nightLight"), Tr.t("settings.temperatureScreen"), "night_light", "NightLight"],
    [Tr.t("workspaces.communication"), Tr.t("settings.naomiChatDescription"), "chat", "NaomiCommunication"],
    [Tr.t("phone.page"), Tr.t("phone.summary"), "phone", "PhonePage"]
];

const naomiChat = pages.findIndex(page => page[3] === "NaomiCommunication");
const phone = pages.findIndex(page => page[3] === "PhonePage");
const audio = pages.findIndex(page => page[3] === "AudioSettings");
const games = pages.findIndex(page => page[3] === "GameSettings");
const nightLight = pages.findIndex(page => page[3] === "NightLight");
const home = pages.findIndex(page => page[3] === "Home");
const activity = pages.findIndex(page => page[3] === "ActivityPage");
const account = pages.findIndex(page => page[3] === "Account");
const umbrielOverview = pages.findIndex(page => page[3] === "UmbrielOverview");
const umbrielAdvanced = pages.findIndex(page => page[3] === "UmbrielAdvanced");
// The rail is independent of immutable IPC page numbers. Page zero has two views.
const categories = [
    [Tr.t("settings.home"), "home", [home]],
    [Tr.t("settings.appearance"), "palette", [0, 2, 20]],
    [Tr.t("common.desktop"), "panels", [1, 31, 3, 24, 9, 26, 21]],
    [Tr.t("common.apps"), "modules", [25, 10, 14, 27, 18, 28, 29]],
    [Tr.t("common.naomi"), "chat", [30, naomiChat]],
    [Tr.t("settings.devices"), "monitor", [4, nightLight, audio, phone, 11, 16, 22]],
    [Tr.t("settings.windowsAndInput"), "window", [5, 6, 12, 13, 7, 8, umbrielOverview, umbrielAdvanced]],
    [Tr.t("common.system"), "settings", [23, activity, 19]]
];
const styleViews = [
    [Tr.t("settings.themeAndColors"), "palette", [Tr.t("stylePage.components"), Tr.t("stylePage.placement"), Tr.t("common.theme"), Tr.t("common.switchTheme"), Tr.t("common.colorSource"), Tr.t("common.opacityBackground"), Tr.t("common.glass"), Tr.t("common.accent"), Tr.t("common.tintGlass")]],
    [Tr.t("settings.fontsAndSizes"), "keyboard", [Tr.t("common.fonts"), Tr.t("common.body"), Tr.t("common.titles"), Tr.t("common.digits"), Tr.t("common.monospace"), Tr.t("common.sizeText"), Tr.t("common.radiusCorners"), Tr.t("common.spacing")]]
];
function stylePart(label) {
    const part = styleViews.findIndex(v => v[2].includes(label));
    return part === -1 ? 0 : part;
}
const order = categories.reduce((items,c) => items.concat(c[2]), []);
function hasTabs(index, umbriel) { return index === 11 || (umbriel && index === 5); }
function category(page) {return categories.findIndex(c => c[2].includes(page));}
// Keep page indices stable across compositors, including the settings.page IPC.
function supportsPage(index, fork, umbriel) {
    if (index === 8) return !!fork && !umbriel;
    if (index === umbrielOverview || index === umbrielAdvanced) return !!umbriel;
    return !!pages[index];
}
const umbrielDetails = {
    5: Tr.t("settings.layoutWindowsSpacingBordersShadows"),
    6: Tr.t("settings.commandsUmbrielLaunchApps"),
    7: Tr.t("settings.blurEffectsScreen"),
    13: Tr.t("settings.binding"),
    18: Tr.t("settings.terminalApps"),
    20: Tr.t("settings.transitionsHoshiraAnimationsUmbriel"),
    26: Tr.t("settings.screenshotsRecordingScreenPrivacyClipboard")
};
function pageInfo(index, umbriel) {
    const page = pages[index];
    if (!umbriel || !umbrielDetails[index]) return page;
    return [page[0], umbrielDetails[index], page[2], page[3]];
}
// Existing settings.page IDs open the corresponding group on a combined page.
const merged = {10: [25, Tr.t("common.taskbar")], 24: [3, Tr.t("common.calendarCaldav")], 29: [28, Tr.t("common.opencodeIsland")]};
function redirect(index, umbriel, label = "") {
    // Desktop shortcuts still target the original combined Naomi page.
    if (index === 30 && label && [Tr.t("common.aiChat"), Tr.t("common.characterAndChat"), Tr.t("common.chatHistory")].includes(label)) return [naomiChat, label];
    if (index === 7 && !umbriel) return [5, Tr.t("common.blurIntensity")];
    return merged[index];
}
function entries(group, fork, umbriel) {
    const rows = [];
    for (const i of categories[group]?.[2] ?? []) {
        if (i === 0) styleViews.forEach((_, part) => rows.push([0, "", "", part]));
        else if (!redirect(i, umbriel) && supportsPage(i, fork, umbriel)) rows.push([i, ""]);
    }
    return rows;
}
// Target is a field name, visible label or section heading. Last number opens a subpage.
const indicators = [
    ["wifi","Wi-Fi"], ["wired",Tr.t("settings.wired")],
    ["offline",Tr.t("common.offline")], ["bluetooth","Bluetooth"],
    ["monitor",Tr.t("common.captureScreen")], ["mic",Tr.t("common.microphone")],
    ["sound",Tr.t("common.sound")], ["battery",Tr.t("common.battery")], ["bell",Tr.t("settings.externalNotifications")]
];

const searchTargets = umbriel => [
    ...(umbriel ? [
        [11,Tr.t("common.layoutsXkb"),Tr.t("settings.keyboardLayoutKeyboardModelVariants"),0],
        [11,Tr.t("common.switchLayouts"),Tr.t("settings.switchSwitchShortcutXkb"),0],
        [11,Tr.t("common.rememberLayout"),Tr.t("settings.languageWindows"),0],
        [11,Tr.t("common.autoRepeat"),Tr.t("settings.keysSpeedDelay"),0],
        [11,Tr.t("common.enableNumlock"),Tr.t("settings.keyboard"),0],
        [11,Tr.t("common.accessAppsX11"),Tr.t("settings.inputWithout"),0],
        [11,Tr.t("common.sensitivity"),Tr.t("settings.mouseSpeedPointerLibinput"),1],
        [11,Tr.t("common.mouseScroll"),Tr.t("settings.speedScroll"),1],
        [11,Tr.t("common.focusWindows"),Tr.t("settings.focusHover"),1],
        [11,Tr.t("common.cursorUmbriel"),Tr.t("settings.sizeCursorThemeCursorXcursor"),1],
        [11,Tr.t("common.controls"),Tr.t("settings.drag"),1],
        [11,Tr.t("common.touchPanel"),Tr.t("settings.touchpadTouchpad"),2],
        [11,Tr.t("common.touchAndScroll"),Tr.t("settings.touchpadPressDrag"),2],
        [11,Tr.t("common.touchscreen"),Tr.t("settings.touchscreen"),2],
        [11,Tr.t("common.graphicsTablet"),Tr.t("settings.tablet"),2],
        [11,Tr.t("common.threeFinger"),Tr.t("settings.threeFingerGestures"),3],
        [11,Tr.t("common.fourFinger"),Tr.t("settings.fourFingerGestures"),3],
        [11,Tr.t("common.dragScreen"),Tr.t("settings.gesturesScrollWidth"),3]
    ] : []),
    [phone,Tr.t("phone.title"),Tr.t("phone.search")],
    [nightLight,Tr.t("common.nightLight"),Tr.t("settings.nightModeNightLightNightlight")],
    [nightLight,Tr.t("common.warm"),Tr.t("settings.temperatureScreenLight")],
    [nightLight,Tr.t("common.grayscale"),Tr.t("settings.grayscale")],
    [nightLight,Tr.t("common.scheduled"),Tr.t("settings.nightLightTimeGo")],
    [audio,Tr.t("common.outputs"),Tr.t("settings.soundAudioHdmi")], [audio,Tr.t("common.inputs"),Tr.t("settings.microphoneRecordingSoundAudio")],
    [activity,Tr.t("common.time"),Tr.t("settings.focusActivityTime")],
    [22,Tr.t("common.autoLock"),Tr.t("settings.lockPasswordProtection")],[22,Tr.t("common.blankScreens"),Tr.t("settings.poweroffMonitorsDpms")],[22,Tr.t("common.sleep"),Tr.t("settings.idleKeywords")],
    [23,Tr.t("common.updates"),Tr.t("settings.frequencyInterval")],
    [23,Tr.t("common.aur"),Tr.t("settings.packageKeywords")],
    [23,Tr.t("common.archLinux"),Tr.t("settings.aurPacmanSystem")],
    [19,Tr.t("common.state"),Tr.t("settings.diagnosticsSystemdCoreInterfaceMusic")],
    [27,Tr.t("common.gameMode"),Tr.t("settings.gamesSteamAutoAppId")],
    [28,Tr.t("common.artificialIntelligence"),Tr.t("settings.aiOpenaiApiModelsIntegrations")],
    [28,Tr.t("common.parameters"),Tr.t("settings.temperatureTopPTemperature")],
    [naomiChat,Tr.t("common.chatHistory"),Tr.t("settings.naomiClearHistoryPrivacy")],
    [naomiChat,Tr.t("common.characterAndChat"),Tr.t("settings.naomiName")],
    [naomiChat,Tr.t("common.aiChat"),Tr.t("settings.naomiNaomiAiChatsHistory")],
    ...(umbriel ? [] : [
        [18,Tr.t("common.bordersWindows"),Tr.t("settings.paletteBiriNiri")],
        [18,Tr.t("common.systemTheme"),Tr.t("settings.integrationsGtkQtXdgDesktop")],
        [18,Tr.t("common.themeCursor"),Tr.t("settings.pointerXcursor")], [18,Tr.t("common.sizeCursor"),Tr.t("settings.pointer")],
        [18,Tr.t("common.iconTheme"),Tr.t("settings.iconsApps")]
    ]),
    [18,"Kitty",Tr.t("settings.terminalFontTransparency")],
    [18,"Fastfetch",Tr.t("settings.logoTerminal")], [18,"btop",Tr.t("settings.paletteTerminal")],
    [18,"Fish",Tr.t("settings.commandsTerminal")], [18,"bat",Tr.t("settings.terminalHighlight")],
    [18,"Zed",Tr.t("settings.editorTheme")], [18,"Strata",Tr.t("settings.theme")],
    [18,"Starship",Tr.t("settings.terminalPrompt")],
    [0,Tr.t("common.monospace"),Tr.t("settings.fontMonoTerminal")],
    [16,"CryptoPro NGate",Tr.t("settings.vpnNetworkConnectionNgate")],
    [16,"WireGuard",Tr.t("settings.vpnNetworkProfileConfigWg")], [16,"Rawline",Tr.t("settings.vpnNetworkThroneTunApi")],
    [28,Tr.t("common.opencodeIsland"),Tr.t("settings.showQuakeLiveActivities")],
    [28,Tr.t("common.modelOpencode"),Tr.t("settings.defaultChats")],
    [30,Tr.t("common.showNaomi"),Tr.t("settings.naomiEnablePoweroffDesktop")],
    [30,Tr.t("naomiSettings.model"),Tr.t("settings.naomiModel")],
    [30,Tr.t("common.outfit"),Tr.t("settings.naomiNaomi")],
    [30,Tr.t("common.baseOutfit"),Tr.t("settings.naomiNaomiRemoveOutfitWithout")],
    [30,Tr.t("common.ears"),Tr.t("settings.naomiNaomiEars")],
    [30,Tr.t("common.headphones"),Tr.t("settings.naomiNaomiMusicPlayerPause")],
    [30,Tr.t("common.wardrobe3d"),Tr.t("settings.naomiNaomiOutfitEclipseNova")],
    [30,Tr.t("common.accent3d"),Tr.t("settings.naomiNaomiWardrobeColor")],
    [30,Tr.t("common.sizeNaomi"),Tr.t("settings.naomiScaleHeight")],
    [30,Tr.t("common.hideFullscreen"),Tr.t("settings.naomiNaomiGames")],
    [26,umbriel ? Tr.t("common.privacy") : Tr.t("common.sharingPrivacy"),Tr.t("settings.recordingScreenHideNaomiNotifications")],
    [30,umbriel ? Tr.t("common.hideNaomiScreens") : Tr.t("common.hideScreen"),Tr.t("settings.naomiNaomiPrivacyRecording")],
    [28,Tr.t("common.limitsPanels"),Tr.t("settings.codexCliAiUsageFrequency")],
    [28,"ChatGPT",Tr.t("settings.limits")],[28,"OpenRouter",Tr.t("settings.balanceKey")],
    [1,Tr.t("common.osd"),Tr.t("settings.volumeMicrophoneBrightnessLayoutOsd")],
    [1,Tr.t("common.layout"),Tr.t("settings.languageKeyboard")],
    ...indicators.map(row => [1,row[1],Tr.t("settings.iconsCenterControls")+row[0]]),
    [3,Tr.t("common.calendarCaldav"),Tr.t("settings.eventsSync")],
    [26,Tr.t("common.clipboard"),Tr.t("settings.history")],[26,Tr.t("common.recordHistory"),Tr.t("settings.clipboardClipboard")],
    [26,Tr.t("common.recordingScreen"),Tr.t("settings.videoScreencast")],[26,Tr.t("common.limit"),Tr.t("settings.compressionKeywords")],
    [26,Tr.t("common.formatVideo"),Tr.t("settings.recordingScreenMkvMp4Webm")],[26,Tr.t("common.frequencyFps"),Tr.t("settings.frameRateKeywords")],
    [3,Tr.t("common.weather"),Tr.t("settings.city")],
    [26,Tr.t("common.screenshots"),Tr.t("settings.screenshotScreenColorSizeThickness")],
    [0,Tr.t("common.body"),Tr.t("settings.fontOnestFonts")], [0,Tr.t("common.titles"),Tr.t("settings.font")], [0,Tr.t("common.digits"),Tr.t("settings.interFont")],
    [0,Tr.t("common.opacityBackground"),Tr.t("settings.glassTransparency")], [0,Tr.t("common.sizeText"),Tr.t("settings.scaleShapeFont")],
    [0,Tr.t("stylePage.components"),Tr.t("stylePage.expressive")],
    [0,Tr.t("stylePage.components"),Tr.t("zones.panelMode") + " · Dynamic / Line"],
    [0,Tr.t("stylePage.placement"),Tr.t("stylePage.edge")],
    [0,Tr.t("common.glass"),Tr.t("settings.glass")+" "+Tr.t("glassChoices.glow")],
    [0,Tr.t("common.radiusCorners"),Tr.t("settings.corners")], [0,Tr.t("common.spacing"),Tr.t("settings.margins")], [20,Tr.t("common.motionHoshira"),Tr.t("settings.durationSpeed")],
    [0,Tr.t("common.switchTheme"),Tr.t("settings.modeBrightnessWallpaper")],
    [0,Tr.t("common.fonts"),Tr.t("settings.fontsSizes")],[0,Tr.t("common.theme"),Tr.t("settings.themeColorsLightDarkLight")],
    [0,Tr.t("common.colorSource"),Tr.t("settings.paletteGlassTintGlassAccent")],
    [1,Tr.t("common.centerControls"),Tr.t("settings.orderIconsNetwork")],[1,Tr.t("common.notifications"),Tr.t("settings.bellKeywords")],[1,Tr.t("common.apps"),Tr.t("settings.taskKeywords")],[1,Tr.t("common.location"),Tr.t("settings.dragOrder")],[1,Tr.t("common.backgroundPanels"),Tr.t("settings.capsulesSolid")],
    ...(umbriel ? [
        [umbrielOverview,Tr.t("common.overviewWorkspaces"),Tr.t("settings.overviewScaleWallpaperScrollKeys")],
        [umbrielOverview,Tr.t("common.blurBackground"),Tr.t("settings.blurOverviewOverview")],
        [umbrielOverview,Tr.t("common.overviewSpread"),Tr.t("settings.spreadMonitorsWorkspaces")],
        [umbrielOverview,Tr.t("common.hotCorners"),Tr.t("settings.actionsDelayHotCorners")],
        [umbrielOverview,Tr.t("common.windowsLaunch"),Tr.t("settings.focusChatsHintKeys")],
        [umbrielOverview,Tr.t("common.appsX11"),Tr.t("settings.xwaylandResolutionScaleXsettings")],
        [umbrielOverview,Tr.t("common.confirmSourceSwitch"),Tr.t("settings.screencastSelectionScreenScreen")],
        [umbrielOverview,Tr.t("common.nvidia"),Tr.t("settings.sync")],
        [umbrielAdvanced,"",Tr.t("settings.configSettingsUmbrielIncludeFiles")]
    ] : [[2,Tr.t("common.blurOverview"),Tr.t("settings.overview")]]),
    [2,Tr.t("common.folder"),Tr.t("settings.gallery")],[2,Tr.t("common.rotationInterval"),Tr.t("settings.rotationKeywords")],
    [3,Tr.t("common.showSeconds"),Tr.t("settings.timeKeywords")],[3,Tr.t("common.value12Format"),Tr.t("settings.clockAmPm")],[3,Tr.t("common.dateFormat"),Tr.t("settings.day")],
    [31,Tr.t("common.fox"),Tr.t("settings.fox")],[31,Tr.t("common.expandDelay"),Tr.t("settings.islandHover")],
    [31,Tr.t("common.islandCards"),Tr.t("settings.islandOrderDateTrackWeather")],
    [31,Tr.t("common.switchCards"),Tr.t("settings.intervalIsland")],
    [31,Tr.t("common.collapseOnPause"),Tr.t("settings.musicPauseIsland")],
    [3,Tr.t("common.eventReminder"),Tr.t("settings.calendarMinutesIsland")],
    [31,Tr.t("common.shelfMiddleClick"),Tr.t("settings.filesIsland")],
    [25,Tr.t("common.startWithRecent"),Tr.t("settings.launcher")],[25,Tr.t("common.alwaysShowIcons"),Tr.t("settings.tray")],
    [25,Tr.t("common.appsOnlyCurrent"),Tr.t("settings.filter")],[25,Tr.t("common.maxWidthButtonsApps"),Tr.t("settings.panel")],
    [4,Tr.t("common.frequency"),Tr.t("settings.refreshRate")],[4,Tr.t("common.scale"),"dpi"],[4,Tr.t("common.rotationPrefix"),Tr.t("settings.orientation")],[4,Tr.t("common.resolution"),Tr.t("settings.modeKeywords")],
    [4,Tr.t("settings.primaryHoshira"),Tr.t("settings.screen")],[4,"VRR",Tr.t("settings.frequencyAdaptiveSync")],
    ...(umbriel ? [] : [[4,Tr.t("common.profiles"),Tr.t("settings.schemes")]]),
    ...(umbriel ? [
        [4,Tr.t("common.location"),Tr.t("settings.screensPositionMonitors")],
        [5,Tr.t("common.interval"),Tr.t("settings.marginsGap"),0],
        [5,Tr.t("common.borders"),Tr.t("settings.bordersWindowsBorderThicknessRadius"),1],
        [5,Tr.t("common.modeDefault"),Tr.t("settings.layoutWindowsLayoutMasterDwindle"),0],
        [5,Tr.t("common.scrolling"),Tr.t("settings.widthScrollScrolling"),0],
        [5,Tr.t("common.drag"),Tr.t("settings.bindingWindows"),0],
        [5,Tr.t("common.tabBar"),Tr.t("settings.windowsTabs"),3],
        [5,Tr.t("common.buttonsTitle"),Tr.t("settings.titlesWindowsTitlebar"),2],
        [6,Tr.t("common.add"),Tr.t("settings.shortcutsCommandLaunchAppsKeys")],
        [7,Tr.t("common.backgroundBlur"),Tr.t("settings.blurTransparency")],
        [7,Tr.t("common.filters"),Tr.t("settings.shaderFilterScreenPresetsCursor")],
        [20,Tr.t("common.windowMotion"),Tr.t("settings.umbrielAnimationsAnimationWindowsOverview")]
    ] : [
        [5,Tr.t("common.widthWindows"),Tr.t("settings.autoWidth")],
        [5,Tr.t("common.betweenWindows"),Tr.t("settings.marginsGaps")],[5,Tr.t("common.thickness"),Tr.t("settings.focus")],[5,Tr.t("common.thicknessBorders"),Tr.t("settings.bordersBorder")],
        [5,Tr.t("common.columns"),Tr.t("settings.width")],[6,Tr.t("common.add"),Tr.t("settings.shortcutsCommand")],
        [5,Tr.t("common.blurIntensity"),Tr.t("settings.effectsBlur")],
        [20,Tr.t("common.windowMotion"),Tr.t("settings.niriBiriAnimationsWindowsWorkspaces")]
    ]),
    [5,Tr.t("common.shadows"),Tr.t("settings.shadowBlur"),umbriel ? 1 : -1],
    [20,Tr.t("common.generalItems"),Tr.t("settings.settings")],[20,Tr.t("common.panelNotifications"),Tr.t("settings.bannersMenu")],[20,Tr.t("common.islandMusic"),Tr.t("settings.playerTransitions")],[20,Tr.t("common.desktop"),Tr.t("settings.widgets")],
    [21,Tr.t("common.recognitionText"),Tr.t("settings.ocrTesseract")],[21,Tr.t("common.translationWithoutNetwork"),Tr.t("settings.languageModelsArgos")],
    [8,Tr.t("common.springMotion"),Tr.t("settings.dragFade")],[8,Tr.t("common.filterScreen"),Tr.t("settings.nightModeTemperature")],
    [8,Tr.t("common.windowShader"),Tr.t("settings.colorApps")],[9,Tr.t("common.enableSchedule"),Tr.t("settings.quietHoursKeywords")],
    [9,Tr.t("common.manualDnd"),Tr.t("settings.quietKeywords")],[9,Tr.t("common.soundNotifications"),Tr.t("settings.sounds")],[9,Tr.t("common.showBanner"),Tr.t("settings.notifications")],
    [9,Tr.t("alerts.quietMode"),Tr.t("settings.temporaryQuietKeywords")],
    [9,Tr.t("common.persistNotifications"),Tr.t("settings.persistNotificationsKeywords")],
    [9,Tr.t("settings.retention"),Tr.t("settings.retentionKeywords")],[9,Tr.t("common.rulesApps"),Tr.t("settings.exceptions")],
    [25,Tr.t("common.systemTray"),Tr.t("settings.hideIconsIcons")],[25,Tr.t("common.taskbar"),Tr.t("settings.buttonsApps")],[25,Tr.t("common.launcherHistory"),Tr.t("settings.clearHistoryLaunches")],
    [25,Tr.t("common.launchesApps"),Tr.t("settings.frequencyHistory")],
    ...(umbriel ? [
        [11,Tr.t("common.switcherWindowsAltTab"),Tr.t("settings.altTabWindowsCurrent"),0],
        [11,Tr.t("common.cursorTrail"),Tr.t("settings.mouseMotionBlur"),1],
        [12,Tr.t("common.addRule"),Tr.t("settings.rulesWindowsConditionsTransparencyWindow")],
        [13,Tr.t("common.addDesktop"),Tr.t("settings.workspacesOrderNameBindingWorkspace")],
        [14,Tr.t("common.umbriel"),Tr.t("settings.launchAppsCommandsAutostart")]
    ] : [
        [11,Tr.t("common.switcherWindowsAltTab"),Tr.t("settings.altTabSizeWindowsCurrent"),0],
        [11,Tr.t("common.switchLayouts"),Tr.t("settings.switchSwitchXkb"),0],
        [11,Tr.t("common.layoutsXkb"),Tr.t("settings.keyboardLanguageLayout"),0],[11,Tr.t("common.autoRepeat"),Tr.t("settings.speedDelayKeys"),0],
        [11,Tr.t("common.cursorTrail"),Tr.t("settings.mouseMotionBlur"),1],
        [11,Tr.t("common.speed"),Tr.t("settings.mouse"),1],[11,Tr.t("common.focus"),Tr.t("settings.mouseFocus"),1],
        [11,Tr.t("common.dragScreen"),Tr.t("settings.desktopSwitchKeywords"),3],
        [11,Tr.t("common.touchAndScroll"),Tr.t("settings.panelTouchpad"),2],
        [11,Tr.t("common.tapToClick"),Tr.t("settings.touchpad"),2],[11,Tr.t("common.gestures"),Tr.t("settings.gestures"),3],
        [12,Tr.t("common.addRule"),Tr.t("settings.transparencyWindowAppId")],[13,Tr.t("common.addDesktop"),Tr.t("settings.workspacesNameBinding")],[14,Tr.t("common.add"),Tr.t("settings.commands")]
    ])
];
// Keep previously advertised page names usable in both search boxes.
const previousNames = {
    [Tr.t("common.naomi").toLowerCase()]: [30, ""], naomi: [30, ""],
    [Tr.t("previousPages.modules")]: [3, ""], [Tr.t("previousPages.clockWeather")]: [3, ""], [Tr.t("previousPages.calendar")]: [3, Tr.t("common.calendarCaldav")],
    [Tr.t("previousPages.applications")]: [25, Tr.t("common.taskbar")], [Tr.t("previousPages.tasksTray")]: [25, Tr.t("common.taskbar")],
    [Tr.t("previousPages.launchTasks")]: [25, ""], [Tr.t("previousPages.launcher")]: [25, ""],
    [Tr.t("previousPages.network")]: [16, ""], [Tr.t("previousPages.languages")]: [21, ""],
    [Tr.t("previousPages.paletteGlass")]: [0, Tr.t("common.colorSource")], [Tr.t("previousPages.scaleShape")]: [0, Tr.t("common.sizeText")]
};
const lens = [11,Tr.t("common.magnifier"),Tr.t("settings.mouseScaleSizeShapeAlt"),1];
const targets = searchTargets(false);
const biriTargets = targets.concat([lens]);
const umbrielTargets = searchTargets(true).concat([lens]);
function normal(value) { return String(value).toLowerCase().replace(/ё/g,"е").trim(); }
function find(query, fork, umbriel) {
    // Preserve the spelling of named tables (for example output.DP-3.scale).
    const path = String(query).trim();
    if (umbriel && /^[a-z_]+(?:\.|\[\d*\])/i.test(path) && normal(path) !== "config.toml")
        return [[umbrielAdvanced, path]];
    const words = normal(query).split(/\s+/).filter(Boolean);
    const available = order.filter(i => !redirect(i, umbriel) && supportsPage(i, fork, umbriel));
    if (!words.length) return available.map(i=>[i,""]);
    const matches = text => words.every(w=>normal(text).includes(w));
    const fields = umbriel ? umbrielTargets : fork ? biriTargets : targets;
    const direct = fields.filter(t => available.includes(t[0]) && matches(t[1]+" "+t[2]));
    const rank = t => normal(t[1]) === normal(query) ? 2 : matches(t[1]) ? 1 : 0;
    direct.sort((a,b) => rank(b) - rank(a));
    const other = available.filter(i=>matches(pages[i][0]+" "+pageInfo(i,umbriel)[1]) && !direct.some(t=>t[0]===i));
    // An exact page name takes priority over keywords on other pages.
    const exact = available.find(i => normal(pages[i][0]) === normal(query));
    const result = direct.concat(other.map(i=>[i,""]));
    const preferred = exact !== undefined ? [exact, ""] : previousNames[normal(query)];
    if (!Array.isArray(preferred)) return result;
    return [preferred, ...result.filter(row => row[0] !== preferred[0] || row[1] !== preferred[1])];
}
