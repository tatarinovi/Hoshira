.pragma library
.import "../i18n/Tr.js" as Tr
.import "RuleInfo.js" as Info

const templates = [
    [Tr.t("umbrielRuleFields.without"), {}],
    [Tr.t("common.messenger"), {default_floating:true, default_floating_size_px:{width:520,height:720}, corner_radius:16}],
    [Tr.t("common.game"), {default_fullscreen:true, vrr:"fullscreen", confine_pointer:true}],
    [Tr.t("umbrielRuleFields.windows"), {default_floating:true, default_pinned:true, default_focused:false,
        default_position:{x:20,y:20,anchor:"bottom_right"}}],
    [Tr.t("umbrielRuleFields.hideRecording"), {block_capture:true}]
]

const patterns = [["app_id",Tr.t("common.idApps")], ["title",Tr.t("common.title")], ["output",Tr.t("common.monitor")], ["xdg_tag",Tr.t("umbriel.xdgTag")]]
const sides = [["left",Tr.t("common.onLeft")], ["right",Tr.t("common.onRight")]]
const anchors = [
    ["top_left",Tr.t("common.topLeft")], ["top",Tr.t("common.top")], ["top_right",Tr.t("common.topRight")],
    ["left",Tr.t("common.onLeft")], ["center",Tr.t("common.center")], ["right",Tr.t("common.onRight")],
    ["bottom_left",Tr.t("common.bottomLeft")], ["bottom",Tr.t("common.bottom")], ["bottom_right",Tr.t("common.bottomRight")]
]

// Поле без указанного типа — необязательный флаг. Отсутствие ключа и false различны.
const sections = [
    [Tr.t("common.conditions"),"rules",Tr.t("umbrielRuleFields.differentConditions"), [
        ["match.layout",Tr.t("common.layout"),"many",[["scrolling",Tr.t("common.scroll")],["dwindle",Tr.t("common.dwindle")],["master",Tr.t("common.master")],["stacking",Tr.t("common.stack")]]],
        ["match.content_type",Tr.t("umbrielRuleFields.matchContentType"),"choice",[["none",Tr.t("umbrielRuleFields.noType")],["photo",Tr.t("umbriel.photo")],["video",Tr.t("umbriel.video")],["game",Tr.t("common.game")]]],
        ["match.is_dialog",Tr.t("common.chat")],
        ["match.is_focused",Tr.t("umbriel.focused")],
        ["match.is_floating",Tr.t("common.floating")],
        ["match.is_fullscreen",Tr.t("umbrielRuleFields.matchIsFullscreen")],
        ["match.is_maximized",Tr.t("umbriel.isMaximized")],
        ["match.is_maximized_to_edges",Tr.t("umbriel.isMaximizedToEdges")],
        ["match.is_pinned",Tr.t("common.pinnedState")],
        ["match.is_scratchpad",Tr.t("umbrielRuleFields.matchIsScratchpad")],
        ["match.is_cast_target",Tr.t("umbrielRuleFields.matchIsCastTarget")],
        ["match.is_alone",Tr.t("umbrielRuleFields.matchIsAlone")],
        ["match.is_only_window",Tr.t("umbriel.isOnlyWindow")],
        ["match.at_startup",Tr.t("umbrielRuleFields.matchAtStartup")]
    ]],
    [Tr.t("common.placement"),"panels",Tr.t("umbrielRuleFields.parametersWindows"), [
        ["default_workspace",Tr.t("umbrielRuleFields.defaultWorkspace"),"workspace",Tr.t("umbrielRuleFields.value164Name")],
        ["default_output",Tr.t("common.monitor"),"text",Tr.t("common.exampleDp1")],
        ["default_scratchpad",Tr.t("umbrielRuleFields.defaultScratchpad"),"text",Tr.t("umbrielRuleFields.nameScratchpad")],
        ["default_floating",Tr.t("common.toggleWindowFloating")],
        ["default_pinned",Tr.t("common.pin")],
        ["default_focused",Tr.t("umbrielRuleFields.defaultFocused")],
        ["default_fullscreen",Tr.t("common.fullScreen")],
        ["default_maximize",Tr.t("common.maximized")],
        ["default_maximize_to_edges",Tr.t("umbrielRuleFields.defaultMaximizeToEdges")],
        ["default_column_display",Tr.t("umbrielRuleFields.defaultColumnDisplay"),"choice",[["normal",Tr.t("umbriel.normal")],["tabbed",Tr.t("common.tabs")]]],
        ["default_scrolling_column",Tr.t("umbriel.column"),"text",Tr.t("umbrielRuleFields.generalNameGroupsWindows")],
        ["default_scrolling_column_order",Tr.t("umbriel.defaultScrollingColumnOrder"),"int",-2147483648,2147483647]
    ]],
    [Tr.t("umbrielRuleFields.sizePosition"),"window",Tr.t("umbrielRuleFields.specifySizesNeed"), [
        ["default_floating_size_px.width",Tr.t("umbrielRuleFields.defaultFloatingSizePxWidth"),"int",1,100000],
        ["default_floating_size_px.height",Tr.t("umbrielRuleFields.defaultFloatingSizePxHeight"),"int",1,100000],
        ["default_floating_size.width",Tr.t("umbrielRuleFields.defaultFloatingSizeWidth"),"float",0.1,1],
        ["default_floating_size.height",Tr.t("umbrielRuleFields.defaultFloatingSizeHeight"),"float",0.1,1],
        ["default_position.anchor",Tr.t("umbriel.anchor"),"choice",anchors],
        ["default_position.x",Tr.t("umbrielRuleFields.defaultPositionX"),"int",-100000,100000],
        ["default_position.y",Tr.t("umbrielRuleFields.defaultPositionY"),"int",-100000,100000],
        ["default_scrolling_extent",Tr.t("umbrielRuleFields.defaultScrollingExtent"),"float",0.1,4],
        ["default_scrolling_extent_px",Tr.t("umbrielRuleFields.defaultScrollingExtentPx"),"int",1,100000]
    ]],
    [Tr.t("common.appearance"),"palette",Tr.t("umbrielRuleFields.colorsRrggbbRrggbbaa"), [
        ["opacity",Tr.t("common.opacity"),"float",0,1],
        ["dim_behind",Tr.t("common.dimBackground"),"float",0,1],
        ["corner_radius",Tr.t("common.radius"),"int",0,100],
        ["shadow",Tr.t("umbriel.shadow")],
        ["border_width",Tr.t("common.thicknessBorders"),"int",0,100],
        ["outer_border_width",Tr.t("umbrielRuleFields.outerBorderWidth"),"int",0,100],
        ["border_color_focused",Tr.t("umbrielRuleFields.borderColorFocused"),"color"],
        ["border_color_unfocused",Tr.t("umbriel.borderUnfocused"),"color"],
        ["border_color_outer",Tr.t("common.border"),"color"],
        ["blur",Tr.t("common.blur")],
        ["blur_popups",Tr.t("umbrielRuleFields.blurPopups")],
        ["blur_optimized",Tr.t("umbrielRuleFields.blurOptimized")],
        ["blur_client_requests",Tr.t("umbrielRuleFields.blurClientRequests")],
        ["blur_ignore_alpha",Tr.t("umbrielRuleFields.blurIgnoreAlpha"),"float",0,1],
        ["window_effect",Tr.t("umbriel.windowEffect"),"text",Tr.t("umbrielRuleFields.nameOff")],
        ["backdrop_effect",Tr.t("umbrielRuleFields.backdropEffect"),"text",Tr.t("umbrielRuleFields.nameOff")],
        ["border_effect",Tr.t("umbriel.borderEffect"),"text",Tr.t("umbrielRuleFields.nameOff")],
        ["border_effect_unfocused",Tr.t("umbriel.borderEffectUnfocused")]
    ]],
    [Tr.t("common.behavior"),"settings","", [
        ["block_capture",Tr.t("umbrielRuleFields.hideRecording")],
        ["focus_on_activate",Tr.t("umbrielRuleFields.focusOnActivate")],
        ["attach_to_parent",Tr.t("umbrielRuleFields.attachToParent")],
        ["windowed_fullscreen",Tr.t("umbrielRuleFields.windowedFullscreen")],
        ["allow_shortcuts_inhibit",Tr.t("umbrielRuleFields.allowShortcutsInhibit")],
        ["background_render",Tr.t("umbrielRuleFields.backgroundRender")],
        ["confine_pointer",Tr.t("umbriel.confinePointer")],
        ["touchpad_scroll_factor",Tr.t("umbrielRuleFields.touchpadScrollFactor"),"float",0.1,10],
        ["vrr",Tr.t("umbrielRuleFields.vrr"),"choice",[["disabled",Tr.t("common.offShort")],["always",Tr.t("common.always")],["fullscreen",Tr.t("common.fullScreen")]]],
        ["hdr","HDR","choice",[["off",Tr.t("common.offShort")],["on",Tr.t("common.on")],["auto",Tr.t("common.auto")],["fullscreen",Tr.t("common.fullScreen")]]]
    ]],
    ["Tearing","monitor",Tr.t("umbrielRuleFields.tearingInfo"), [
        ["tearing",Tr.t("umbrielRuleFields.tearing")]
    ]],
    [Tr.t("common.title"),"window",Tr.t("umbrielRuleFields.orderButtonsText"), [
        ["title_bar",Tr.t("umbrielRuleFields.titleBar"),"choice",[["on",Tr.t("common.on")],["negotiated",Tr.t("common.negotiated")],["forced",Tr.t("common.always")],["off",Tr.t("common.offShort")]]],
        ["title_bar_height",Tr.t("common.height"),"int",16,128],
        ["title_bar_font",Tr.t("common.font"),"text",Tr.t("umbrielRuleFields.exampleOnest10")],
        ["title_bar_title_align",Tr.t("common.text"),"choice",[...sides,["center",Tr.t("common.center")]]],
        ["title_bar_buttons",Tr.t("umbrielRuleFields.titleBarButtons"),"many",[["minimize",Tr.t("common.collapse")],["maximize",Tr.t("common.maximized")],["close",Tr.t("common.close")]]],
        ["title_bar_button_position",Tr.t("umbrielRuleFields.titleBarButtonPosition"),"choice",sides],
        ["title_bar_button_size",Tr.t("umbriel.buttonSize"),"int",-1,128],
        ["title_bar_button_padding",Tr.t("umbrielRuleFields.titleBarButtonPadding"),"int",-1,100],
        ["title_bar_button_gap",Tr.t("umbrielRuleFields.titleBarButtonGap"),"int",0,100],
        ["title_bar_button_corner_radius",Tr.t("common.radius"),"int",-1,100],
        ["title_bar_button_background",Tr.t("umbriel.buttonBackground")],
        ["title_bar_button_glyph",Tr.t("umbrielRuleFields.titleBarButtonGlyph"),"choice",[["always",Tr.t("common.always")],["hover",Tr.t("common.hover")],["never",Tr.t("common.never")]]],
        ["title_bar_button_glyph_size",Tr.t("umbriel.buttonGlyphSize"),"int",-1,128],
        ["title_bar_button_glyph_stroke",Tr.t("umbrielRuleFields.titleBarButtonGlyphStroke"),"float",-1,16]
    ]],
    [Tr.t("umbrielRuleFields.colorsTitle"),"palette","", [
        ["title_bar_background",Tr.t("umbrielRuleFields.titleBarBackground"),"color"],
        ["title_bar_background_unfocused",Tr.t("umbriel.backgroundUnfocused"),"color"],
        ["title_bar_text",Tr.t("umbrielRuleFields.titleBarText"),"color"],
        ["title_bar_text_unfocused",Tr.t("umbriel.textUnfocused"),"color"],
        ...[["minimize",Tr.t("common.collapse")],["maximize",Tr.t("common.maximized")],["close",Tr.t("common.close")]].reduce((rows,button) => rows.concat([
            ["title_bar_"+button[0],button[1]+Tr.t("umbrielRuleFields.background"),"color"],
            ["title_bar_"+button[0]+"_glyph",button[1]+Tr.t("umbrielRuleFields.icon"),"color"],
            ["title_bar_"+button[0]+"_glyph_hover",button[1]+Tr.t("umbrielRuleFields.onHover"),"color"]
        ]), [])
    ]]
]

function array(value) {
    return value == null ? [] : Array.isArray(value) ? value : [value]
}

// В Umbriel 1.1 нет ключа exclude. Якорь обязателен — поиск идёт по подстроке.
const negative = "^(?![\\s\\S]*(?:"
const ending = "))[\\s\\S]*$"
function exclude(pattern) {
    return negative + pattern + ending
}
function excluded(value) {
    return typeof value === "string" && value.startsWith(negative) && value.endsWith(ending)
}
function expression(value) {
    return excluded(value) ? value.slice(negative.length,-ending.length) : value
}
function describe(pattern) {
    const text = expression(pattern)
    return (excluded(pattern) ? Tr.t("umbrielRuleFields.except") : "") + (Info.literal(text) || text)
}

function read(rule, path) {
    return path.split(".").reduce((obj, part) => obj?.[part], rule)
}

function change(rule, path, value) {
    const result = Object.assign({}, rule)
    const [key, sub] = path.split(".")
    if (sub) {
        const group = change(rule[key] ?? {}, sub, value)
        if (key === "default_position") {
            if (value != null) {
                group.x = group.x ?? 0
                group.y = group.y ?? 0
            } else if (sub !== "anchor") {
                delete group.x
                delete group.y
                delete group.anchor
            }
        }
        value = Object.keys(group).length ? group : null
    }
    if (value == null) delete result[key]
    else result[key] = value
    return result
}

function summary(rule, conditions) {
    const parts = []
    const groups = conditions ? sections.slice(0,1) : sections.slice(1)
    if (conditions) {
        for (const [key,title] of patterns) {
            const values = array(rule.match?.[key])
            if (values.length) parts.push((key === "app_id" ? "" : title+" · ") + values.map(describe).join(Tr.t("umbrielRuleFields.orInfix")))
        }
    }
    for (const section of groups) {
        for (const [path,title,kind,options] of section[3]) {
            const value = read(rule,path)
            if (value == null) continue
            if (!kind) parts.push((value ? "" : Tr.t("umbrielRuleFields.nonePrefix")) + title)
            else if (kind === "choice" || kind === "many") {
                if (kind === "many" && path === "match.layout" && !array(value).length) continue
                const labels = array(value).map(v => options.find(o => o[0] === v)?.[1] ?? v)
                parts.push(title + " · " + (labels.join(", ") || Tr.t("umbrielRuleFields.noneLower")))
            } else parts.push(title + " " + value)
        }
    }
    const known = groups.reduce((keys,s) => keys.concat(s[3].map(f => f[0].split(".")[conditions ? 1 : 0])), [])
    if (conditions) known.push(...patterns.map(p => p[0]))
    else known.push("match")
    for (const key of Object.keys(conditions ? (rule.match ?? {}) : rule)) {
        if (!known.includes(key)) parts.push(key)
    }
    return parts.join("  ·  ")
}
