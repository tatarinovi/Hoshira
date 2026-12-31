.pragma library
.import "../i18n/Tr.js" as Tr

// Повторяющиеся ветки (например, layout у столов и панелей) используют один словарь.
const labels = {
    general: Tr.t("common.general"), appearance: Tr.t("common.appearance"), colors: Tr.t("umbriel.colors"), animation: Tr.t("umbriel.animation"),
    drm: Tr.t("umbriel.drm"), effects: Tr.t("settings.effects"), environment: Tr.t("umbriel.environment"),
    events: Tr.t("umbriel.events"), global_shortcuts: Tr.t("umbriel.globalShortcuts"),
    hot_corners: Tr.t("umbriel.hotCorners"), include: Tr.t("umbriel.include"), input: Tr.t("common.inputDevices"),
    keybinds: Tr.t("common.shortcuts"), layer_rule: Tr.t("umbriel.layerRule"), layout: Tr.t("umbriel.layout"),
    output: Tr.t("common.monitors"), overview: Tr.t("common.overview"), scratchpad: Tr.t("umbriel.scratchpad"),
    screencast: Tr.t("umbriel.screencast"), security_context_rule: Tr.t("umbriel.securityContextRule"),
    window_rule: Tr.t("common.windowRules"), workspace: Tr.t("common.desktop"), workspaces: Tr.t("common.workspaces"),
    enabled: Tr.t("common.enable"), name: Tr.t("common.name"), index: Tr.t("umbriel.index"), order: Tr.t("umbriel.order"), mode: Tr.t("common.mode"),
    style: Tr.t("common.style"), action: Tr.t("common.action"), kind: Tr.t("umbriel.kind"), match: Tr.t("common.conditions"), position: Tr.t("common.position"),
    width: Tr.t("common.width"), height: Tr.t("common.height"), x: Tr.t("common.positionX"), y: Tr.t("common.positionY"),
    horizontal: Tr.t("common.horizontal"), vertical: Tr.t("common.vertical"), left: Tr.t("common.onLeft"), right: Tr.t("common.onRight"),
    up: Tr.t("common.up"), down: Tr.t("common.down"), top: Tr.t("common.top"), bottom: Tr.t("common.bottom"), top_left: Tr.t("umbriel.topLeft"),
    top_right: Tr.t("umbriel.topRight"), bottom_left: Tr.t("umbriel.bottomLeft"), bottom_right: Tr.t("umbriel.bottomRight"),
    optional: Tr.t("umbriel.optional"), files: Tr.t("umbriel.files"), lid_close: Tr.t("umbriel.lidClose"),
    lid_open: Tr.t("umbriel.lidOpen"), ignored_devices: Tr.t("umbriel.ignoredDevices"),
    ignored_pci_addresses: Tr.t("umbriel.ignoredPciAddresses"), mod_key: Tr.t("umbriel.modKey"), show_cheatsheet: Tr.t("umbriel.showCheatsheet"),
    attach_modal_dialogs: Tr.t("umbriel.attachModalDialogs"), autostart: Tr.t("umbriel.autostart"),
    focus_on_activate: Tr.t("umbriel.focusOnActivate"), honor_restored_maximize: Tr.t("umbriel.honorRestoredMaximize"),
    nvidia_sync_workaround: Tr.t("umbriel.nvidiaSyncWorkaround"), xwayland: Tr.t("umbriel.xwayland"),
    xwayland_native_resolution: Tr.t("umbriel.xwaylandNativeResolution"), xwayland_primary_output: Tr.t("umbriel.xwaylandPrimaryOutput"),
    xwayland_xsettings: Tr.t("umbriel.xwaylandXsettings"), disable_dynamic_confirmation: Tr.t("umbriel.disableDynamicConfirmation"),
    allow_when_inhibited: Tr.t("umbriel.allowWhenInhibited"), allow_when_locked: Tr.t("umbriel.allowWhenLocked"),
    cooldown_ms: Tr.t("common.intervalMs"), release: Tr.t("umbriel.release"), repeat: Tr.t("common.autoRepeat"),
    submap: Tr.t("umbriel.submap"), delay_ms: Tr.t("umbriel.delayMs"), duration_ms: Tr.t("umbriel.durationMs"),
    dialogs: Tr.t("umbriel.dialogs"), dim: Tr.t("umbriel.dim"), dim_unfocused: Tr.t("umbriel.dimUnfocused"),
    layers: Tr.t("umbriel.layers"), windows_drag: Tr.t("common.dragWindows"), windows_in: Tr.t("umbriel.windowsIn"),
    windows_out: Tr.t("umbriel.windowsOut"), windows_minimize: Tr.t("umbriel.windowsMinimize"), windows_move: Tr.t("umbriel.windowsMove"),
    windows_opacity: Tr.t("umbriel.windowsOpacity"), windows_resize: Tr.t("umbriel.windowsResize"),
    curve: Tr.t("umbriel.curve"), workspace_curve: Tr.t("umbriel.workspaceCurve"), beziers: Tr.t("umbriel.beziers"),
    springs: Tr.t("umbriel.springs"), damping: Tr.t("common.damping"), stiffness: Tr.t("common.stiffness"), coupling: Tr.t("umbriel.coupling"),
    physics: Tr.t("umbriel.physics"), max_displacement_px: Tr.t("umbriel.maxDisplacementPx"),
    pointer_response: Tr.t("umbriel.pointerResponse"), settle_after_pause_s: Tr.t("umbriel.settleAfterPauseS"),
    effect: Tr.t("umbriel.effect"), scale: Tr.t("common.scale"), blur: Tr.t("common.blur"), brightness: Tr.t("common.brightness"), contrast: Tr.t("common.contrast"),
    client_requests: Tr.t("umbriel.clientRequests"), noise: Tr.t("umbriel.noise"), optimized: Tr.t("umbriel.optimized"), passes: Tr.t("common.passes"),
    radius: Tr.t("umbriel.radius"), saturation: Tr.t("common.saturation"), border: Tr.t("common.frame"), border_width: Tr.t("umbriel.borderWidth"),
    corner_radius: Tr.t("umbriel.cornerRadius"), outer_border_width: Tr.t("umbriel.outerBorderWidth"),
    drag_opacity: Tr.t("common.dragOpacity"), opaque_fullscreen: Tr.t("umbriel.opaqueFullscreen"),
    prefer_no_csd: Tr.t("umbriel.preferNoCsd"), shadow: Tr.t("umbriel.shadow"),
    offset_x: Tr.t("common.offsetX"), offset_y: Tr.t("common.offsetY"), softness: Tr.t("common.softness"),
    tab_bar: Tr.t("common.tabBar"), font: Tr.t("common.font"), gap: Tr.t("umbriel.gap"), hide_when_single: Tr.t("umbriel.hideWhenSingle"),
    max_tabs: Tr.t("umbriel.maxTabs"), overflow: Tr.t("umbriel.overflow"), padding: Tr.t("umbriel.padding"), tab_gap: Tr.t("umbriel.tabGap"),
    title_align: Tr.t("umbriel.titleAlign"), title_format: Tr.t("umbriel.titleFormat"), visible: Tr.t("umbriel.visible"),
    title_bar: Tr.t("umbriel.titleBar"), button_background: Tr.t("umbriel.buttonBackground"), button_corner_radius: Tr.t("common.radiusButtons"),
    button_gap: Tr.t("umbriel.buttonGap"), button_glyph: Tr.t("umbriel.buttonGlyph"), button_glyph_size: Tr.t("umbriel.buttonGlyphSize"),
    button_glyph_stroke: Tr.t("umbriel.buttonGlyphStroke"), button_padding: Tr.t("umbriel.buttonPadding"), button_position: Tr.t("umbriel.buttonPosition"),
    button_size: Tr.t("umbriel.buttonSize"), buttons: Tr.t("common.orderButtons"), accent_primary: Tr.t("umbriel.accentPrimary"),
    accent_secondary: Tr.t("umbriel.accentSecondary"), backdrop: Tr.t("umbriel.backdrop"), background: Tr.t("umbriel.background"), focused: Tr.t("umbriel.focused"),
    outer: Tr.t("umbriel.outer"), unfocused: Tr.t("umbriel.unfocused"), error: Tr.t("common.error"), warning: Tr.t("umbriel.warning"),
    insert_hint: Tr.t("umbriel.insertHint"), background_tint: Tr.t("umbriel.backgroundTint"), badge: Tr.t("umbriel.badge"),
    workspace_background: Tr.t("common.desktopBackground"), active: Tr.t("umbriel.active"), active_text: Tr.t("umbriel.activeText"),
    active_unfocused: Tr.t("umbriel.activeUnfocused"), active_unfocused_text: Tr.t("umbriel.activeUnfocusedText"),
    urgent: Tr.t("umbriel.urgent"), urgent_text: Tr.t("umbriel.urgentText"), text: Tr.t("common.text"), text_muted: Tr.t("umbriel.textMuted"),
    text_primary: Tr.t("common.body"), text_unfocused: Tr.t("umbriel.textUnfocused"), background_unfocused: Tr.t("umbriel.backgroundUnfocused"),
    close: Tr.t("common.close"), close_glyph: Tr.t("umbriel.closeGlyph"), close_glyph_hover: Tr.t("umbriel.closeGlyphHover"),
    minimize: Tr.t("common.collapse"), minimize_glyph: Tr.t("umbriel.minimizeGlyph"), minimize_glyph_hover: Tr.t("umbriel.minimizeGlyphHover"),
    maximize: Tr.t("common.maximized"), maximize_glyph: Tr.t("umbriel.maximizeGlyph"), maximize_glyph_hover: Tr.t("umbriel.maximizeGlyphHover"),
    border_unfocused: Tr.t("umbriel.borderUnfocused"), cursor: Tr.t("common.cursor"), in_capture: Tr.t("umbriel.inCapture"),
    max_fps: Tr.t("umbriel.maxFps"), pool: Tr.t("umbriel.pool"), choose: Tr.t("umbriel.choose"), selection: Tr.t("umbriel.selection"),
    preset: Tr.t("umbriel.presets"), animated: Tr.t("umbriel.animated"), light: Tr.t("common.glow"), intensity: Tr.t("umbriel.intensity"),
    spread: Tr.t("umbriel.spread"), threshold: Tr.t("umbriel.threshold"), overlay: Tr.t("umbriel.overlay"), palette: Tr.t("umbriel.palette"), shader: Tr.t("umbriel.shader"),
    speed: Tr.t("common.speed"), screen: Tr.t("common.screen"), screen_cast: Tr.t("common.captureScreen"), window: Tr.t("common.window"),
    client_window_drag: Tr.t("umbriel.clientWindowDrag"), follows_focus: Tr.t("umbriel.followsFocus"),
    hardware_cursor: Tr.t("common.hardwareCursor"), hide_on_touch: Tr.t("umbriel.hideOnTouch"), hide_timeout_ms: Tr.t("umbriel.hideTimeoutMs"),
    hide_when_typing: Tr.t("common.hideText"), size: Tr.t("common.size"), theme: Tr.t("common.theme"), warp_on_open: Tr.t("umbriel.warpOnOpen"),
    device: Tr.t("umbriel.device"), accel_profile: Tr.t("umbriel.accelProfile"), click_method: Tr.t("umbriel.clickMethod"),
    disable_while_typing: Tr.t("common.disableText"), drag_lock: Tr.t("common.dragLock"), left_handed: Tr.t("common.leftHanded"),
    model: Tr.t("common.modelKeyboard"), natural_scroll: Tr.t("common.naturalScroll"), options: Tr.t("umbriel.options"),
    repeat_delay: Tr.t("umbriel.repeatDelay"), repeat_rate: Tr.t("umbriel.repeatRate"), scroll_button: Tr.t("umbriel.scrollButton"),
    scroll_button_lock: Tr.t("umbriel.scrollButtonLock"), scroll_method: Tr.t("common.scrollMethod"), sensitivity: Tr.t("common.sensitivity"),
    tap: Tr.t("common.tapToClick"), tap_and_drag: Tr.t("umbriel.tapAndDrag"), tap_button_map: Tr.t("umbriel.tapButtonMap"),
    variant: Tr.t("umbriel.variant"), drag_edge_scroll: Tr.t("umbriel.dragEdgeScroll"), max_speed: Tr.t("common.maxSpeed"),
    trigger_zone: Tr.t("umbriel.triggerZone"), focus: Tr.t("umbriel.focus"), follows_mouse: Tr.t("umbriel.followsMouse"),
    follows_mouse_max_scroll: Tr.t("umbriel.followsMouseMaxScroll"), hover_raise_delay_ms: Tr.t("umbriel.hoverRaiseDelayMs"),
    hover_raises: Tr.t("common.raiseOnHover"), refocus_raises: Tr.t("common.raiseOnFocus"),
    keyboard: Tr.t("common.keyboard"), numlock_toggle: Tr.t("umbriel.numlockToggle"), track_layout: Tr.t("common.rememberLayout"),
    middle_click_paste: Tr.t("umbriel.middleClickPaste"), mod_right_double_click: Tr.t("umbriel.modRightDoubleClick"),
    mouse: Tr.t("common.mouse"), scroll_factor: Tr.t("umbriel.scrollFactor"), tablet: Tr.t("common.graphicsTablet"),
    calibration_matrix: Tr.t("common.calibrationMatrix"), map_to_focused_output: Tr.t("umbriel.mapToFocusedOutput"),
    map_to_focused_window: Tr.t("umbriel.mapToFocusedWindow"), map_to_output: Tr.t("umbriel.mapToOutput"),
    tiled_edge_resize: Tr.t("common.resizeTiles"), touch: Tr.t("common.touchscreen"), touchpad: Tr.t("common.touchpad"),
    disable_on_external_mouse: Tr.t("common.disableOnConnect"), gestures: Tr.t("common.gestures"), four_finger: Tr.t("common.fourFinger"),
    three_finger: Tr.t("common.threeFinger"), window_drag_toggle: Tr.t("umbriel.windowDragToggle"),
    x11_input_allow: Tr.t("umbriel.x11InputAllow"), block_capture: Tr.t("umbriel.blockCapture"),
    blur_ignore_alpha: Tr.t("umbriel.blurIgnoreAlpha"), blur_optimized: Tr.t("umbriel.blurOptimized"),
    blur_popups: Tr.t("umbriel.blurPopups"), dim_behind: Tr.t("umbriel.dimBehind"), at_startup: Tr.t("common.startup"),
    layer: Tr.t("umbriel.layer"), namespace: Tr.t("umbriel.namespace"), client_maximize: Tr.t("umbriel.clientMaximize"),
    dwindle: Tr.t("umbriel.dwindle"), new_toward_cursor: Tr.t("umbriel.newTowardCursor"), preserve_split: Tr.t("umbriel.preserveSplit"),
    extent_presets: Tr.t("umbriel.extentPresets"), master: Tr.t("umbriel.master"), default_width_fraction: Tr.t("umbriel.defaultWidthFraction"),
    new_becomes_master: Tr.t("umbriel.newBecomesMaster"), new_on_top: Tr.t("umbriel.newOnTop"),
    new_exits_fullscreen: Tr.t("umbriel.newExitsFullscreen"), scrolling: Tr.t("umbriel.scrolling"),
    center_focused: Tr.t("umbriel.centerFocused"), center_on_overview_select: Tr.t("umbriel.centerOnOverviewSelect"),
    center_underfull_strip: Tr.t("umbriel.centerUnderfullStrip"), default_extent_fraction: Tr.t("umbriel.defaultExtentFraction"),
    scroll_step: Tr.t("umbriel.scrollStep"), stacking: Tr.t("umbriel.stacking"), drop_zone_actions: Tr.t("umbriel.dropZoneActions"),
    drop_zones: Tr.t("umbriel.dropZones"), struts: Tr.t("umbriel.struts"), tabs: Tr.t("common.tabs"), default_display: Tr.t("umbriel.defaultDisplay"),
    middle_click_closes: Tr.t("umbriel.middleClickCloses"), new_tab_position: Tr.t("common.place"),
    scroll_switches_tabs: Tr.t("umbriel.scrollSwitchesTabs"), wrap_focus: Tr.t("umbriel.wrapFocus"),
    bit_depth: Tr.t("umbriel.bitDepth"), color_profile: Tr.t("umbriel.colorProfile"), cyclic_workspaces: Tr.t("umbriel.cyclicWorkspaces"),
    direct_scanout: Tr.t("umbriel.directScanout"), focus_at_startup: Tr.t("umbriel.focusAtStartup"), hdr: Tr.t("umbriel.hdr"),
    min_workspaces: Tr.t("umbriel.minWorkspaces"), screen_cast_effect: Tr.t("umbriel.screenCastEffect"),
    screen_effect: Tr.t("umbriel.screenEffect"), sdr_gamut: Tr.t("umbriel.sdrGamut"), sdr_transfer: Tr.t("umbriel.sdrTransfer"),
    sdr_white: Tr.t("umbriel.sdrWhite"), tearing: Tr.t("umbriel.tearing"), transform: Tr.t("umbriel.transform"),
    vrr: Tr.t("umbriel.vrr"), workspace_axis: Tr.t("umbriel.workspaceAxis"), background_blur: Tr.t("common.backgroundBlur"),
    close_buttons: Tr.t("umbriel.closeButtons"), right_button_pan: Tr.t("umbriel.rightButtonPan"),
    scroll_factor_horizontal: Tr.t("common.horizontalScroll"), scroll_factor_vertical: Tr.t("umbriel.scrollFactorVertical"),
    shortcut_keys: Tr.t("umbriel.shortcutKeys"), shortcuts: Tr.t("umbriel.shortcuts"), all_outputs: Tr.t("common.allMonitors"),
    all_workspaces: Tr.t("umbriel.allWorkspaces"), workspace_strip: Tr.t("umbriel.workspaceStrip"), titles: Tr.t("common.titlesWindows"),
    workspace_wallpaper: Tr.t("umbriel.workspaceWallpaper"), zoom: Tr.t("common.zoom"), capture_launches: Tr.t("umbriel.captureLaunches"),
    hide_when_empty: Tr.t("umbriel.hideWhenEmpty"), modal: Tr.t("umbriel.modal"), proportional_size: Tr.t("umbriel.proportionalSize"),
    spawn_when_empty: Tr.t("umbriel.spawnWhenEmpty"), sticky: Tr.t("umbriel.onAllWorkspaces"),
    allow_globals: Tr.t("umbriel.allowGlobals"), app_id: Tr.t("umbriel.appId"), sandbox_engine: Tr.t("umbriel.sandboxEngine"),
    allow_shortcuts_inhibit: Tr.t("umbriel.allowShortcutsInhibit"), attach_to_parent: Tr.t("umbriel.attachToParent"),
    backdrop_effect: Tr.t("umbriel.backdropEffect"), background_render: Tr.t("umbriel.backgroundRender"), blur_client_requests: Tr.t("umbriel.blurClientRequests"),
    border_color_focused: Tr.t("umbriel.borderColorFocused"), border_color_outer: Tr.t("umbriel.borderColorOuter"),
    border_color_unfocused: Tr.t("umbriel.borderColorUnfocused"), border_effect: Tr.t("umbriel.borderEffect"), border_effect_unfocused: Tr.t("umbriel.borderEffectUnfocused"),
    confine_pointer: Tr.t("umbriel.confinePointer"), default_column_display: Tr.t("umbriel.defaultColumnDisplay"),
    default_floating: Tr.t("umbriel.defaultFloating"), default_floating_size: Tr.t("umbriel.defaultFloatingSize"),
    default_floating_size_px: Tr.t("umbriel.defaultFloatingSizePx"), default_focused: Tr.t("umbriel.defaultFocused"),
    default_fullscreen: Tr.t("umbriel.defaultFullscreen"), default_maximize: Tr.t("umbriel.defaultMaximize"),
    default_maximize_to_edges: Tr.t("umbriel.defaultMaximizeToEdges"), default_output: Tr.t("umbriel.defaultOutput"), default_pinned: Tr.t("umbriel.defaultPinned"),
    default_position: Tr.t("umbriel.defaultPosition"), anchor: Tr.t("umbriel.anchor"), default_scratchpad: Tr.t("umbriel.defaultScratchpad"),
    default_scrolling_column: Tr.t("umbriel.defaultScrollingColumn"), default_scrolling_column_order: Tr.t("umbriel.defaultScrollingColumnOrder"),
    default_scrolling_extent: Tr.t("umbriel.defaultScrollingExtent"), default_scrolling_extent_px: Tr.t("umbriel.defaultScrollingExtentPx"),
    default_workspace: Tr.t("umbriel.defaultWorkspace"), content_type: Tr.t("umbriel.contentType"), is_alone: Tr.t("umbriel.isAlone"),
    is_cast_target: Tr.t("umbriel.isCastTarget"), is_dialog: Tr.t("common.chat"), is_floating: Tr.t("common.toggleWindowFloating"), is_focused: Tr.t("umbriel.isFocused"),
    is_fullscreen: Tr.t("common.fullScreen"), is_maximized: Tr.t("umbriel.isMaximized"), is_maximized_to_edges: Tr.t("umbriel.isMaximizedToEdges"),
    is_only_window: Tr.t("umbriel.isOnlyWindow"), is_pinned: Tr.t("common.pinnedState"), is_scratchpad: Tr.t("umbriel.isScratchpad"),
    title: Tr.t("umbriel.titleWindows"), xdg_tag: Tr.t("umbriel.xdgTag"), opacity: Tr.t("common.opacity"), touchpad_scroll_factor: Tr.t("umbriel.touchpadScrollFactor"),
    window_effect: Tr.t("umbriel.windowEffect"), windowed_fullscreen: Tr.t("umbriel.windowedFullscreen"), home_output: Tr.t("umbriel.homeOutput"),
    persistent: Tr.t("common.keepEmptyDesktop"), back_and_forth: Tr.t("umbriel.backAndForth"),
    cross_output_switch: Tr.t("umbriel.crossOutputSwitch"), empty_above: Tr.t("umbriel.emptyAbove")
}

const specific = {
    "include.files": Tr.t("umbriel.includeFiles"), "include.optional.files": Tr.t("umbriel.includeOptionalFiles"),
    "environment.<name>": Tr.t("umbriel.value"), "global_shortcuts.<name>": Tr.t("common.app"),
    "global_shortcuts.<name>.<name>": Tr.t("umbriel.shortcutActions"), "keybinds.<name>": Tr.t("umbriel.bindingKeys"),
    "animation.beziers.<name>": Tr.t("umbriel.controlPoints"), "animation.springs.<name>": Tr.t("common.spring"),
    "effects.preset.<name>": Tr.t("umbriel.effect"), "effects.pool.<name>": Tr.t("umbriel.preset"), "output.<name>": Tr.t("common.monitor"),
    "output.<name>.mode": Tr.t("common.resolutionFrequency"), "input.keyboard.layout": Tr.t("umbriel.inputKeyboardLayout"),
    "input.device[].layout": Tr.t("umbriel.inputKeyboardLayout"), "overview.spread": Tr.t("common.overviewSpread"),
    "workspace[].output": Tr.t("umbriel.monitor"), "window_rule[].match.output": Tr.t("umbriel.monitorWindows"),
    "layout.gap": Tr.t("umbriel.layoutGap")
}

function title(path) {
    const key = path.split(".").pop().replace("[]", "")
    if (key.startsWith("title_bar_"))
        return labels.title_bar + " · " + (labels[key.slice(10)] || key)
    return specific[path] || labels[key] || key
}

const tips = {
    "include.files": Tr.t("umbriel.includeFilesHint"),
    "include.optional.files": Tr.t("umbriel.includeOptionalFilesHint"),
    "environment.<name>": Tr.t("umbriel.nameValueWithoutToml"),
    "global_shortcuts.<name>.<name>": Tr.t("umbriel.selectAppActionEnterShortcut"),
    "general.autostart": Tr.t("umbriel.generalAutostart"),
    "input.x11_input_allow": Tr.t("umbriel.inputX11InputAllow"),
    "screencast.disable_dynamic_confirmation": Tr.t("umbriel.screencastDisableDynamicConfirmation"),
    "input.tablet.calibration_matrix": Tr.t("umbriel.inputTabletCalibrationMatrix"),
    "output.<name>.position": Tr.t("umbriel.positionMonitorFirstXY"),
    "output.<name>.workspaces": Tr.t("umbriel.selectModeSpecify"),
    "window_rule[].default_workspace": Tr.t("umbriel.specifyNameName"),
    "security_context_rule[].allow_globals": Tr.t("umbriel.waylandRulesNeedList"),
    "effects.pool.<name>.choose": Tr.t("umbriel.presetNameRule"),
    "keybinds.<name>.allow_when_locked": Tr.t("umbriel.actionAvailableScreen")
}

const formats = {
    effect: Tr.t("umbriel.effectHint"),
    curve: Tr.t("umbriel.curveHint"),
    action: Tr.t("umbriel.action"),
    regex: Tr.t("umbriel.regex"),
    path: Tr.t("umbriel.path"), pci_address: Tr.t("umbriel.pciAddress"),
    output_mode: Tr.t("umbriel.outputMode"),
    accel_profile: Tr.t("umbriel.accelProfileHint"),
    bezier: Tr.t("umbriel.bezier")
}

const types = {
    bool: Tr.t("umbriel.bool"), color: Tr.t("umbriel.color"), enum: Tr.t("umbriel.enum"),
    int: Tr.t("common.integer"), float: Tr.t("common.number"), string: Tr.t("umbriel.string"), int_array: Tr.t("umbriel.intArray"),
    float_array: Tr.t("umbriel.floatArray"), string_array: Tr.t("umbriel.stringArray"), string_or_table: Tr.t("umbriel.stringOrTable"),
    float_or_table: Tr.t("umbriel.floatOrTable"), enum_or_array: Tr.t("umbriel.enumOrArray"),
    int_or_string: Tr.t("umbriel.intOrString"), int_or_string_array: Tr.t("umbriel.intOrStringArray"), string_or_string_array: Tr.t("umbriel.stringOrStringArray")
}

function normalized(text) {
    return text.toLowerCase().replace(/ё/g, "е").trim()
}

function catalog(schema) {
    const sections = []
    const fields = []
    for (const opt of schema) {
        if (["table", "map", "array_of_tables"].includes(opt.type)) continue
        const parts = opt.path.split(".")
        const section = parts[0].replace("[]", "")
        if (!sections.includes(section)) sections.push(section)
        const name = title(opt.path)
        const parents = parts.slice(0, -1).map((p, i) => title(parts.slice(0, i + 1).join(".")))
        const trail = parents.join("  ·  ")
        const tip = tips[opt.path] || formats[opt.format] || ""
        const kind = types[opt.type] || opt.type
        const index = parts.findIndex(part => part.endsWith("[]"))
        const array = index < 0 ? [] : parts.slice(0, index + 1).map(p => p.replace("[]", ""))
        const names = []
        parts.forEach((part, i) => { if (part === "<name>") names.push(i) })
        const searchable = normalized([opt.path, opt.path.replace(/\[\]|\.<name>/g, ""), name, trail, tip, kind].join(" "))
        fields.push({opt, section, name, trail, tip, kind, searchable, parts, names, array})
    }
    return {sections, fields}
}

// A click on a search result may supply a concrete name or array index,
// whereas the compositor describes only output.<name>.scale and window_rule[].
function addressed(fields, query) {
    const path = query.trim()
    if (!path.includes(".") || path.includes("<name>")) return null
    const parts = path.match(/(?:[^."]+|"[^"]*")+/g) ?? []
    const indexed = parts.find(p => /\[\d+\]$/.test(p))
    const row = indexed ? Number(indexed.match(/\[(\d+)\]$/)[1]) : 0
    const keys = parts.map(p => p.replace(/\[\d+\]$/, "[]").replace(/^"(.*)"$/, "$1"))
    for (const f of fields) {
        if ((!f.names.length && !indexed) || keys.length !== f.parts.length) continue
        if (f.parts.every((p, i) => p === "<name>" || keys[i].toLowerCase() === p))
            return {path: f.opt.path, names: f.names.map(i => keys[i]), row}
    }
    return null
}

function filter(fields, section, query) {
    const text = normalized(query)
    const words = text.split(/\s+/)
    const matches = fields.filter(f => (!section || section === f.section) && words.every(word => f.searchable.includes(word)))
    // Точное совпадение должно открываться первым даже у похожих полей, например input.mouse.scroll_factor.
    const exact = matches.findIndex(f => f.opt.path === text || normalized(f.name) === text)
    if (exact > 0) matches.unshift(matches.splice(exact, 1)[0])
    return matches
}

const choices = {
    MouseBack: Tr.t("common.back"), MouseForward: Tr.t("common.forward"), MouseLeft: Tr.t("common.left"), MouseMiddle: Tr.t("common.middle"), MouseRight: Tr.t("common.right"),
    adaptive: Tr.t("umbriel.adaptive"), after_active: Tr.t("umbriel.afterActive"), all: Tr.t("common.all"), always: Tr.t("common.always"), auto: Tr.t("common.auto"),
    button_areas: Tr.t("umbriel.buttonAreas"), center: Tr.t("common.center"), clickfinger: Tr.t("common.clickfinger"), column: Tr.t("umbriel.column"),
    disabled: Tr.t("common.disabled"), dynamic: Tr.t("umbriel.dynamic"), edge: Tr.t("common.edge"), edges: Tr.t("umbriel.edges"), end: Tr.t("common.end"),
    fade: Tr.t("common.damping"), flat: Tr.t("common.flat"), flipped: Tr.t("common.mirror"), "flipped-90": Tr.t("umbriel.flipped90"),
    "flipped-180": Tr.t("umbriel.flipped180"), "flipped-270": Tr.t("umbriel.flipped270"), floating: Tr.t("umbriel.floating"),
    forced: Tr.t("umbriel.forced"), fullscreen: Tr.t("common.fullScreen"), fullscreen_any: Tr.t("umbriel.fullscreenAny"),
    game: Tr.t("common.game"), global: Tr.t("common.shared"), hover: Tr.t("common.hover"), indicator: Tr.t("umbriel.indicator"), left_middle_right: Tr.t("common.leftMiddleRight"),
    left_right_middle: Tr.t("common.leftRightMiddle"), native: Tr.t("umbriel.native"), negotiated: Tr.t("common.negotiated"),
    never: Tr.t("common.never"), none: Tr.t("common.no"), normal: Tr.t("umbriel.normal"), off: Tr.t("common.offShort"), on: Tr.t("common.on"), on_overflow: Tr.t("umbriel.overflow"),
    overview_spread: Tr.t("common.overviewSpread"), photo: Tr.t("umbriel.photo"), pinned: Tr.t("common.pinned"), popin: Tr.t("umbriel.popin"),
    pull: Tr.t("umbriel.pull"), random: Tr.t("umbriel.random"), region: Tr.t("umbriel.region"), reveal: Tr.t("common.reveal"), round_robin: Tr.t("umbriel.roundRobin"),
    scroll: Tr.t("common.scrollAction"), shrink: Tr.t("umbriel.shrink"), slide: Tr.t("common.slide"), sloppy: Tr.t("umbriel.sloppy"), sticky: Tr.t("umbriel.sticky"),
    tabbed: Tr.t("common.tabs"), tiled: Tr.t("umbriel.tiled"), timeout: Tr.t("umbriel.timeout"), two_finger: Tr.t("common.twoFinger"),
    unused_first: Tr.t("umbriel.unusedFirst"), video: Tr.t("umbriel.video")
}

function choice(value) {
    return choices[value] || labels[value] || value
}
