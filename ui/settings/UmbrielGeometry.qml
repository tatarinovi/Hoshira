pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    Layout.fillWidth: true
    spacing: 16
    enabled: source.ready && !source.busy

    property int tab: 0
    readonly property var alignment: [["left", Tr.t("common.onLeft")], ["center", Tr.t("common.center")], ["right", Tr.t("common.onRight")]]
    readonly property string mode: source.get("layout.mode", "scrolling")
    readonly property real extent: source.get("layout.scrolling.default_extent_fraction", -1)
    readonly property var presets: source.get("layout.extent_presets", [1/3, 0.5, 2/3])
    readonly property int barHeight: source.get("appearance.title_bar.height", 28)
    readonly property int buttonSize: source.get("appearance.title_bar.button_size", -1)
    readonly property var buttonLabels: ({ minimize: Tr.t("common.collapse"), maximize: Tr.t("common.maximized"), close: Tr.t("common.close") })
    readonly property var buttons: source.get("appearance.title_bar.buttons", ["minimize", "maximize", "close"])

    component Note: PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
    }
    component Caption: Note {
        color: Tokens.text
        font.pixelSize: Tokens.body
    }
    component Restore: ResetButton {
        required property string path
        objectName: path + ".reset"
        enabled: page.source.has(path)
        hint: page.source.inherited(path, null) === null ? Tr.t("common.defaultValue") : Tr.t("umbrielGeometry.fromFile")
        onClicked: page.source.reset(path)
    }
    component Heading: RowLayout {
        id: fieldHeading
        required property string title
        required property string path
        Layout.fillWidth: true
        Caption { text: fieldHeading.title }
        Restore { path: fieldHeading.path; field: fieldHeading.title }
    }
    component Toggle: RowLayout {
        id: toggle
        required property string title
        required property string path
        required property bool fallback
        Layout.fillWidth: true
        Caption { text: toggle.title }
        QuickSwitch {
            objectName: toggle.path
            Accessible.name: toggle.title
            checkedState: page.source.get(toggle.path, toggle.fallback)
            onClicked: page.source.set(toggle.path, !checkedState)
        }
        Restore { path: toggle.path; field: toggle.title }
    }
    component Choice: ColumnLayout {
        id: choice
        required property string title
        required property string path
        required property string fallback
        required property var options
        readonly property string current: page.source.get(path, fallback)
        Layout.fillWidth: true
        spacing: 2
        Heading { title: choice.title; path: choice.path }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: choice.options
                ActionButton {
                    required property var modelData
                    objectName: choice.path + "." + modelData[0]
                    text: modelData[1]
                    Accessible.name: choice.title + " · " + text
                    selected: choice.current === modelData[0]
                    onClicked: page.source.set(choice.path, modelData[0])
                }
            }
        }
    }
    component TextOption: RowLayout {
        id: option
        required property string title
        required property string path
        required property string fallback
        Layout.fillWidth: true
        Caption { text: option.title; Layout.preferredWidth: 140 }
        Field {
            Layout.fillWidth: true
            Layout.minimumWidth: 112
            Layout.preferredWidth: 260
            objectName: option.path
            Accessible.name: option.title
            text: page.source.get(option.path, option.fallback)
            onTextEdited: page.source.set(option.path, text)
        }
        Restore { path: option.path; field: option.title }
    }

    // У ползунка отступов рабочий диапазон уже допустимого. Поле принимает весь диапазон.
    component ValueEditor: RowLayout {
        id: editor
        required property string title
        required property real current
        required property real minimum
        required property real maximum
        property string suffix: "px"
        property real step: 1
        property bool fractional: false
        signal edited(real value)
        Layout.fillWidth: true
        spacing: 6
        LevelSlider {
            id: slider
            Layout.fillWidth: true
            Layout.minimumWidth: 42
            Accessible.name: editor.title
            from: editor.minimum < -256 ? Math.min(editor.current, -256) : editor.minimum
            to: editor.maximum > 1000 ? Math.max(editor.current, 256) : editor.maximum
            value: editor.current
            stepSize: editor.step
            snapMode: LevelSlider.SnapAlways
            onMoved: if (!pressed) editor.edited(value)
            onPressedChanged: if (enabled && !pressed && value !== editor.current) editor.edited(value)
        }
        Field {
            id: entry
            objectName: editor.objectName + ".input"
            Layout.preferredWidth: 84
            Accessible.name: editor.title + " · " + editor.suffix
            font.family: Tokens.numberFont
            horizontalAlignment: TextInput.AlignRight
            selectByMouse: true
            leftPadding: 5
            rightPadding: 5
            readonly property real displayed: slider.pressed ? slider.value : editor.current
            readonly property string formatted: String(Number(displayed.toFixed(4))).replace(".", ",")
            text: formatted
            readonly property real number: Number(text.replace(",", "."))
            readonly property bool valid: /^-?\d+([.,]\d+)?$/.test(text) && (editor.fractional || Number.isInteger(number))
                && number >= editor.minimum && number <= editor.maximum
            color: valid ? Tokens.text : Tokens.warning
            onEditingFinished: {
                if (enabled && valid && text !== formatted) editor.edited(number);
                text = Qt.binding(() => entry.formatted);
            }
            Keys.onEscapePressed: text = Qt.binding(() => entry.formatted)
            Hint {
                showing: entry.activeFocus && !entry.valid
                text: (editor.fractional ? Tr.t("common.number") : Tr.t("common.integer")) + Tr.t("umbrielGeometry.from") + editor.minimum + Tr.t("common.untilInfix") + editor.maximum
            }
        }
        PageText { text: editor.suffix; visible: !!text }
    }
    component Measure: ColumnLayout {
        id: measure
        required property string title
        required property string path
        required property real fallback
        property real minimum: 0
        required property real maximum
        property string suffix: "px"
        property real step: 1
        property string autoLabel: ""
        property real manualValue: minimum
        readonly property real factor: suffix === "%" ? 100 : 1
        readonly property real current: page.source.get(path, fallback)
        readonly property bool automatic: !!autoLabel && current === -1
        Layout.fillWidth: true
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            Caption { text: measure.title }
            ActionButton {
                visible: !!measure.autoLabel
                objectName: measure.path + ".auto"
                text: measure.autoLabel
                Accessible.name: measure.title + " · " + text
                selected: measure.automatic
                onClicked: page.source.set(measure.path, measure.automatic ? measure.manualValue : -1)
            }
            Restore { path: measure.path; field: measure.title }
        }
        ValueEditor {
            objectName: measure.path
            visible: !measure.automatic
            title: measure.title
            minimum: measure.minimum * measure.factor
            maximum: measure.maximum * measure.factor
            current: measure.automatic ? minimum : measure.current * measure.factor
            suffix: measure.suffix
            step: measure.step
            fractional: measure.factor > 1 || step < 1
            onEdited: value => page.source.set(measure.path, Number((value / measure.factor).toFixed(10)))
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [Tr.t("common.layout"), Tr.t("common.windows"), Tr.t("common.titles"), Tr.t("common.tabs")]
            ActionButton {
                required property int index
                required property string modelData
                text: modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                selected: page.tab === index
                onClicked: page.tab = index
            }
        }
    }
    SettingsGroup {
        visible: page.tab === 0
        heading: Tr.t("common.windowPlacement")
        icon: "workspace"
        Choice {
            title: Tr.t("common.modeDefault")
            path: "layout.mode"
            fallback: "scrolling"
            options: [["scrolling", Tr.t("common.scrolling")], ["dwindle", Tr.t("common.dwindle")], ["master", Tr.t("common.master")], ["stacking", Tr.t("common.free")]]
        }
        Note {
            text: ({
                scrolling: Tr.t("umbrielGeometry.scrollLayout"),
                dwindle: Tr.t("umbrielGeometry.splitArea"),
                master: Tr.t("umbrielGeometry.otherWindows"),
                stacking: Tr.t("umbrielGeometry.freePlacement")
            })[page.mode] ?? ""
        }
        Measure { title: Tr.t("common.interval"); path: "layout.gap"; fallback: 8; maximum: 500 }
        Choice {
            title: Tr.t("umbrielGeometry.buttonWindows")
            path: "layout.client_maximize"
            fallback: "column"
            options: [["column", Tr.t("umbrielGeometry.column")], ["edges", Tr.t("umbrielGeometry.edges")]]
        }
    }
    SettingsGroup {
        visible: page.tab === 0 && page.mode === "scrolling"
        heading: Tr.t("common.scrolling")
        icon: "panels"
        description: Tr.t("umbrielGeometry.wideColumnsHint")
        RowLayout {
            visible: page.extent < 0
            Layout.fillWidth: true
            Note { text: Tr.t("umbrielGeometry.widthApp") }
            ActionButton {
                text: Tr.t("umbrielGeometry.setWidth")
                onClicked: page.source.set("layout.scrolling.default_extent_fraction", 0.5)
            }
        }
        Measure {
            visible: page.extent >= 0
            title: Tr.t("umbrielGeometry.initialWidth")
            path: "layout.scrolling.default_extent_fraction"
            fallback: 0.5
            minimum: 0.1
            maximum: 4
            suffix: "%"
        }
        Note {
            visible: page.source.inherited("layout.scrolling.default_extent_fraction", null) !== null
            text: Tr.t("umbrielGeometry.resetWidth")
        }
        Choice {
            title: Tr.t("umbrielGeometry.centerActive")
            path: "layout.scrolling.center_focused"
            fallback: "never"
            options: [["never", Tr.t("umbrielGeometry.never")], ["on_overflow", Tr.t("common.onOverflow")], ["always", Tr.t("common.always")]]
        }
        Toggle { title: Tr.t("umbrielGeometry.centerScreen"); path: "layout.scrolling.center_underfull_strip"; fallback: true }
        Toggle { title: Tr.t("umbrielGeometry.center"); path: "layout.scrolling.center_on_overview_select"; fallback: false }
        Measure { title: Tr.t("umbrielGeometry.scroll"); path: "layout.scrolling.scroll_step"; fallback: 60; minimum: 1; maximum: 1000 }
    }
    SettingsGroup {
        visible: page.tab === 0 && page.mode === "dwindle"
        heading: Tr.t("umbrielGeometry.divideArea")
        icon: "panels"
        Toggle { title: Tr.t("umbrielGeometry.direction"); path: "layout.dwindle.preserve_split"; fallback: false }
        Toggle { title: Tr.t("umbrielGeometry.window"); path: "layout.dwindle.new_toward_cursor"; fallback: false }
    }
    SettingsGroup {
        visible: page.tab === 0 && page.mode === "master"
        heading: Tr.t("common.master")
        icon: "window"
        Choice { title: Tr.t("common.position"); path: "layout.master.position"; fallback: "left"; options: page.alignment }
        Measure { title: Tr.t("umbrielGeometry.initialWidth"); path: "layout.master.default_width_fraction"; fallback: 0.55; minimum: 0.1; maximum: 0.9; suffix: "%" }
        Toggle { title: Tr.t("umbrielGeometry.makeNewWindowMain"); path: "layout.master.new_becomes_master"; fallback: false }
        Toggle { title: Tr.t("umbrielGeometry.newWindowPlacement"); path: "layout.master.new_on_top"; fallback: true }
    }
    SettingsGroup {
        visible: page.tab === 0 && page.mode === "stacking"
        heading: Tr.t("common.drag")
        icon: "monitor"
        description: Tr.t("umbrielGeometry.defaultWindowScreen")
        Toggle { title: Tr.t("umbrielGeometry.usePlacementZones"); path: "layout.stacking.drop_zones"; fallback: true }
        Repeater {
            model: [["left", Tr.t("umbrielGeometry.left")], ["right", Tr.t("umbrielGeometry.right")], ["top", Tr.t("umbrielGeometry.top")], ["bottom", Tr.t("umbrielGeometry.bottom")],
                ["top_left", Tr.t("umbrielGeometry.topLeft")], ["top_right", Tr.t("umbrielGeometry.topRight")], ["bottom_left", Tr.t("umbrielGeometry.bottomLeft")], ["bottom_right", Tr.t("umbrielGeometry.bottomRight")]]
            Choice {
                required property var modelData
                visible: page.source.get("layout.stacking.drop_zones", true)
                title: modelData[1]
                path: "layout.stacking.drop_zone_actions." + modelData[0]
                fallback: "region"
                options: [["region", Tr.t("umbrielGeometry.region")], ["maximize", Tr.t("common.maximized")], ["none", Tr.t("umbrielGeometry.none")]]
            }
        }
    }
    SettingsGroup {
        visible: page.tab === 0
        heading: Tr.t("umbrielGeometry.variants")
        icon: "window"
        description: Tr.t("umbrielGeometry.sizes10Until400")
        Heading { title: Tr.t("umbrielGeometry.screenFraction"); path: "layout.extent_presets" }
        Repeater {
            model: page.presets.length
            RowLayout {
                id: preset
                required property int index
                Layout.fillWidth: true
                ValueEditor {
                    title: Tr.t("umbrielGeometry.sizePrefix") + (preset.index + 1)
                    objectName: "layout.extent_presets." + preset.index
                    current: (page.presets[preset.index] ?? 0.5) * 100
                    minimum: 10
                    maximum: 400
                    fractional: true
                    suffix: "%"
                    onEdited: value => {
                        const next = page.presets.slice();
                        next[preset.index] = value / 100;
                        page.source.set("layout.extent_presets", next);
                    }
                }
                ActionButton {
                    text: "−"
                    Accessible.name: Tr.t("umbrielGeometry.deleteSize") + (preset.index + 1)
                    enabled: page.presets.length > 1
                    onClicked: page.source.set("layout.extent_presets", page.presets.filter((_, i) => i !== preset.index))
                }
            }
        }
        ActionButton {
            text: Tr.t("umbrielGeometry.addSize")
            onClicked: page.source.set("layout.extent_presets", page.presets.concat([1]))
        }
    }
    SettingsGroup {
        visible: page.tab === 0
        heading: Tr.t("umbrielGeometry.marginsScreen")
        description: Tr.t("umbrielGeometry.values65535Until")
        icon: "monitor"
        Repeater {
            model: [["top", Tr.t("common.top")], ["bottom", Tr.t("common.bottom")], ["left", Tr.t("common.onLeft")], ["right", Tr.t("common.onRight")]]
            Measure {
                required property var modelData
                title: modelData[1]
                path: "layout.struts." + modelData[0]
                fallback: 0
                minimum: -65535
                maximum: 65535
            }
        }
    }

    SettingsGroup {
        visible: page.tab === 1
        heading: Tr.t("common.borders")
        icon: "window"
        description: Tr.t("umbrielGeometry.hideBorderHint")
        Rectangle {
            id: preview
            readonly property int shadowX: Math.max(-24, Math.min(24, page.source.get("appearance.shadow.offset_x", 2)))
            readonly property int shadowY: Math.max(-24, Math.min(24, page.source.get("appearance.shadow.offset_y", 2)))
            Layout.fillWidth: true
            implicitHeight: 128
            radius: Tokens.radius
            color: Tokens.hover
            clip: true
            Row {
                anchors.centerIn: parent
                spacing: Math.min(48, page.source.get("layout.gap", 8))
                Repeater {
                    model: 2
                    Item {
                        id: pane
                        required property int index
                        readonly property int rounding: Math.min(36, page.source.get("appearance.corner_radius", 10))
                        readonly property int outer: Math.min(12, page.source.get("appearance.outer_border_width", 0))
                        readonly property int softness: Math.min(20, page.source.get("appearance.shadow.softness", 10) / 2)
                        width: Math.min(216, preview.width * 0.34)
                        height: 76
                        Repeater {
                            model: page.source.get("appearance.shadow.enabled", true) ? 6 : 0
                            Rectangle {
                                required property int index
                                readonly property real spread: pane.softness * index / 5
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: preview.shadowX
                                anchors.verticalCenterOffset: preview.shadowY
                                width: pane.width + 2 * spread
                                height: pane.height + 2 * spread
                                radius: pane.rounding + spread
                                color: Qt.alpha("black", 0.08)
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: pane.rounding
                            color: pane.index === 0 ? Tokens.secondaryAccent : Tokens.divider
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: pane.outer
                                radius: Math.max(0, pane.rounding - pane.outer)
                                border.width: Math.min(12, page.source.get("appearance.border_width", 2))
                                border.color: pane.index === 0 ? Tokens.accent : Tokens.muted
                                color: pane.index === 0 ? Tokens.panel : Tokens.sidebar
                                PageText {
                                    anchors.centerIn: parent
                                    width: Math.max(0, parent.width - 2 * parent.border.width)
                                    horizontalAlignment: Text.AlignHCenter
                                    text: pane.index === 0 ? Tr.t("common.active") : Tr.t("common.adjacent")
                                }
                            }
                        }
                    }
                }
            }
        }
        Measure { title: Tr.t("umbrielGeometry.border"); path: "appearance.border_width"; fallback: 2; maximum: 100 }
        Measure { title: Tr.t("common.border"); path: "appearance.outer_border_width"; fallback: 0; maximum: 100 }
        Measure { title: Tr.t("common.radius"); path: "appearance.corner_radius"; fallback: 10; maximum: 100 }
        Measure { title: Tr.t("common.dragOpacity"); path: "appearance.drag_opacity"; fallback: 0.75; maximum: 1; suffix: "%" }
    }
    SettingsGroup {
        visible: page.tab === 1
        heading: Tr.t("common.shadows")
        icon: "effects"
        Toggle { title: Tr.t("common.showShadows"); path: "appearance.shadow.enabled"; fallback: true }
        ColumnLayout {
            Layout.fillWidth: true
            visible: page.source.get("appearance.shadow.enabled", true)
            Measure { title: Tr.t("common.softness"); path: "appearance.shadow.softness"; fallback: 10; maximum: 200 }
            Measure { title: Tr.t("common.offsetX"); path: "appearance.shadow.offset_x"; fallback: 2; minimum: -200; maximum: 200 }
            Measure { title: Tr.t("common.offsetY"); path: "appearance.shadow.offset_y"; fallback: 2; minimum: -200; maximum: 200 }
        }
    }
    SettingsGroup {
        id: fullscreen
        readonly property string path: "layout.new_exits_fullscreen"
        readonly property var kinds: ["tiled", "floating", "pinned"]
        readonly property var selection: {
            const value = page.source.get(path, []);
            const list = Array.isArray(value) ? value : [value];
            return list.includes("all") ? kinds : list;
        }
        visible: page.tab === 1
        heading: Tr.t("common.fullscreenMode")
        icon: "monitor"
        Toggle { title: Tr.t("umbrielGeometry.transparencyRulesWindows"); path: "appearance.opaque_fullscreen"; fallback: true }
        Heading { title: Tr.t("umbrielGeometry.exitOnNewWindow"); path: fullscreen.path }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["tiled", Tr.t("umbrielGeometry.tiled")], ["floating", Tr.t("common.floating")], ["pinned", Tr.t("common.pinnedItem")], ["all", Tr.t("umbrielGeometry.all")]]
                ActionButton {
                    required property var modelData
                    readonly property string kind: modelData[0]
                    objectName: fullscreen.path + "." + kind
                    text: modelData[1]
                    selected: kind === "all" ? fullscreen.kinds.every(k => fullscreen.selection.includes(k)) : fullscreen.selection.includes(kind)
                    onClicked: {
                        if (kind === "all") page.source.set(fullscreen.path, selected ? [] : "all");
                        else page.source.set(fullscreen.path, selected ? fullscreen.selection.filter(k => k !== kind) : fullscreen.selection.concat([kind]));
                    }
                }
            }
        }
        Note { text: Tr.t("umbrielGeometry.saveModeNew") }
    }

    SettingsGroup {
        visible: page.tab === 2
        heading: Tr.t("umbrielGeometry.appearanceWindows")
        icon: "window"
        Toggle { title: Tr.t("umbrielGeometry.appsAppearanceUmbriel"); path: "appearance.prefer_no_csd"; fallback: true }
        Note { text: Tr.t("umbrielGeometry.apps") }
        Choice {
            title: Tr.t("umbrielGeometry.showTitleUmbriel")
            path: "appearance.title_bar.mode"
            fallback: "off"
            options: [["off", Tr.t("common.never")], ["on", Tr.t("umbrielGeometry.on")], ["negotiated", Tr.t("common.negotiated")], ["forced", Tr.t("common.always")]]
        }
        Note { text: Tr.t("umbrielGeometry.umbrielTitleWindowsWayland") }
        Measure {
            title: Tr.t("umbrielGeometry.heightTitle")
            path: "appearance.title_bar.height"
            fallback: 28
            minimum: Math.max(16, page.buttonSize)
            maximum: 128
        }
        Note {
            visible: page.buttonSize > 16
            text: page.buttonSize > page.barHeight ? Tr.t("umbrielGeometry.sizeButtonsUntilTitleSelect")
                : Tr.t("umbrielGeometry.height") + page.buttonSize + Tr.t("umbrielGeometry.pxFirstSizeButtons")
            color: page.buttonSize > page.barHeight ? Tokens.warning : Tokens.muted
        }
        TextOption { title: Tr.t("common.font"); path: "appearance.title_bar.font"; fallback: "sans 10" }
        Choice { title: Tr.t("umbrielGeometry.alignText"); path: "appearance.title_bar.title_align"; fallback: "left"; options: page.alignment }
    }
    SettingsGroup {
        visible: page.tab === 2
        heading: Tr.t("common.buttonsTitle")
        icon: "panels"
        description: Tr.t("umbrielGeometry.orderTextWindowsSelection")
        Choice {
            title: Tr.t("umbrielGeometry.side")
            path: "appearance.title_bar.button_position"
            fallback: "right"
            options: [["left", Tr.t("common.onLeft")], ["right", Tr.t("common.onRight")]]
        }
        Heading { title: Tr.t("common.orderButtons"); path: "appearance.title_bar.buttons" }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Object.keys(page.buttonLabels)
                ActionButton {
                    required property string modelData
                    readonly property int position: page.buttons.indexOf(modelData)
                    objectName: "appearance.title_bar.buttons." + modelData
                    text: (selected ? (position + 1) + " · " : "") + page.buttonLabels[modelData]
                    selected: position >= 0
                    onClicked: page.source.set("appearance.title_bar.buttons", selected
                        ? page.buttons.filter(key => key !== modelData) : page.buttons.concat([modelData]))
                }
            }
        }
        Toggle { title: Tr.t("umbrielGeometry.backgroundButtons"); path: "appearance.title_bar.button_background"; fallback: true }
        Measure {
            title: Tr.t("umbrielGeometry.sizeButtons")
            path: "appearance.title_bar.button_size"
            fallback: -1
            minimum: 1
            maximum: page.barHeight
            autoLabel: Tr.t("common.auto")
            manualValue: Math.round(page.barHeight / 2)
        }
        Measure { title: Tr.t("umbrielGeometry.buttonGap"); path: "appearance.title_bar.button_gap"; fallback: 8; maximum: 100 }
        Measure { title: Tr.t("umbrielGeometry.titleInset"); path: "appearance.title_bar.button_padding"; fallback: -1; maximum: 100; autoLabel: Tr.t("common.auto") }
        Measure {
            title: Tr.t("common.radiusButtons")
            path: "appearance.title_bar.button_corner_radius"
            fallback: -1
            maximum: 100
            autoLabel: Tr.t("umbrielGeometry.matchWindow")
            manualValue: page.source.get("appearance.corner_radius", 10)
        }
        Choice {
            title: Tr.t("umbrielGeometry.buttonSymbols")
            path: "appearance.title_bar.button_glyph"
            fallback: "hover"
            options: [["always", Tr.t("common.always")], ["hover", Tr.t("common.hover")], ["never", Tr.t("common.never")]]
        }
        Measure {
            title: Tr.t("umbrielGeometry.symbolSize")
            path: "appearance.title_bar.button_glyph_size"
            fallback: -1
            minimum: 1
            maximum: 128
            autoLabel: Tr.t("common.auto")
            manualValue: Math.max(1, Math.round(page.buttonSize > 0 ? page.buttonSize / 2 : page.barHeight / 4))
        }
        Measure { title: Tr.t("umbrielGeometry.thickness"); path: "appearance.title_bar.button_glyph_stroke"; fallback: -1; minimum: 0.5; maximum: 16; step: 0.1; autoLabel: Tr.t("common.auto") }
    }

    SettingsGroup {
        visible: page.tab === 3
        heading: Tr.t("umbrielGeometry.windowGrouping")
        icon: "workspace"
        Choice {
            title: Tr.t("umbrielGeometry.newColumnsHint")
            path: "layout.tabs.default_display"
            fallback: "normal"
            options: [["normal", Tr.t("umbrielGeometry.normal")], ["tabbed", Tr.t("common.tabs")]]
        }
        Choice {
            title: Tr.t("common.place")
            path: "layout.tabs.new_tab_position"
            fallback: "end"
            options: [["end", Tr.t("common.end")], ["after_active", Tr.t("umbrielGeometry.afterActive")]]
        }
        Toggle { title: Tr.t("umbrielGeometry.wrapTabs"); path: "layout.tabs.wrap_focus"; fallback: true }
        Toggle { title: Tr.t("umbrielGeometry.wheelSwitch"); path: "layout.tabs.scroll_switches_tabs"; fallback: true }
        Toggle { title: Tr.t("umbrielGeometry.close"); path: "layout.tabs.middle_click_closes"; fallback: false }
    }
    SettingsGroup {
        visible: page.tab === 3
        heading: Tr.t("common.tabBar")
        icon: "panels"
        Toggle { title: Tr.t("umbrielGeometry.showPanel"); path: "appearance.tab_bar.visible"; fallback: true }
        Toggle { title: Tr.t("umbrielGeometry.hideSingleTab"); path: "appearance.tab_bar.hide_when_single"; fallback: false }
        Choice {
            title: Tr.t("umbrielGeometry.appearance")
            path: "appearance.tab_bar.style"
            fallback: "titles"
            options: [["titles", Tr.t("common.titles")], ["indicator", Tr.t("umbrielGeometry.indicator")]]
        }
        Choice {
            title: Tr.t("umbrielGeometry.positionPanels")
            path: "appearance.tab_bar.position"
            fallback: "top"
            options: [["top", Tr.t("common.top")], ["bottom", Tr.t("common.bottom")], ["left", Tr.t("common.onLeft")], ["right", Tr.t("common.onRight")]]
        }
        Measure { title: Tr.t("umbrielGeometry.thicknessPanels"); path: "appearance.tab_bar.height"; fallback: 24; minimum: 2; maximum: 400 }
        Measure {
            title: Tr.t("umbrielGeometry.marginWindows")
            path: "appearance.tab_bar.gap"
            fallback: -1
            maximum: 500
            autoLabel: Tr.t("umbrielGeometry.windowGap")
            manualValue: page.source.get("layout.gap", 8)
        }
        Measure { title: Tr.t("umbrielGeometry.tabGap"); path: "appearance.tab_bar.tab_gap"; fallback: 2; maximum: 64 }
        Measure {
            title: Tr.t("umbrielGeometry.radius")
            path: "appearance.tab_bar.corner_radius"
            fallback: -1
            maximum: 100
            autoLabel: Tr.t("umbrielGeometry.matchWindow")
            manualValue: page.source.get("appearance.corner_radius", 10)
        }
        Measure { title: Tr.t("umbrielGeometry.value0WithoutLimits"); path: "appearance.tab_bar.max_tabs"; fallback: 0; maximum: 64; suffix: "" }
        Choice {
            title: Tr.t("umbrielGeometry.tabOverflow")
            path: "appearance.tab_bar.overflow"
            fallback: "scroll"
            options: [["scroll", Tr.t("common.scrollAction")], ["shrink", Tr.t("umbrielGeometry.shrink")]]
        }
    }
    SettingsGroup {
        visible: page.tab === 3 && page.source.get("appearance.tab_bar.style", "titles") === "titles"
        heading: Tr.t("umbrielGeometry.text")
        icon: "window"
        description: Tr.t("umbrielGeometry.titleTitleAppIdId")
        TextOption { title: Tr.t("umbrielGeometry.template"); path: "appearance.tab_bar.title_format"; fallback: "{title}" }
        TextOption { title: Tr.t("common.font"); path: "appearance.tab_bar.font"; fallback: "sans 10" }
        Choice { title: Tr.t("umbrielGeometry.align"); path: "appearance.tab_bar.title_align"; fallback: "center"; options: page.alignment }
        Measure { title: Tr.t("umbrielGeometry.margins"); path: "appearance.tab_bar.padding"; fallback: 8; maximum: 64 }
    }
}
