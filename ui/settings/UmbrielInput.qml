pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    property int tab: 0
    Layout.fillWidth: true
    spacing: 16
    enabled: source.ready && !source.busy

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [Tr.t("common.keyboard"), Tr.t("common.mouse"), Tr.t("common.touchpad"), Tr.t("common.gestures")]
            ActionButton {
                required property string modelData
                required property int index
                Layout.fillWidth: true
                text: modelData
                Layout.preferredWidth: 1
                selected: page.tab === index
                onClicked: page.tab = index
            }
        }
    }

    component Note: PageText { Layout.fillWidth: true; wrapMode: Text.Wrap }
    component Section: ColumnLayout { Layout.fillWidth: true; spacing: Tokens.gap }

    // Для устройства редактируется только выбранная локальная таблица.
    // Отсутствующее значение сохраняет настройки соответствующего класса устройств.
    component Option: RowLayout {
        id: row
        required property string path
        required property string title
        property var fallback: null
        readonly property bool individual: path.startsWith("device.")
        readonly property string key: path.slice(7)
        readonly property var current: individual ? (devices.rule[key] ?? null) : page.source.get(path, fallback)
        readonly property bool local: individual ? current !== null : page.source.has(path)
        property string resetTitle: title
        default property alias fields: slot.data
        Layout.fillWidth: true
        spacing: Tokens.gap
        objectName: path
        function edit(value: var): void {
            if (!page.enabled) return;
            if (individual) devices.change(key, value);
            else if (value === null) page.source.reset(path);
            else page.source.set(path, value);
        }
        Note {
            Layout.fillWidth: false
            Layout.preferredWidth: 152
            Layout.minimumWidth: 104
            text: row.title
            color: Tokens.text
            font.pixelSize: Tokens.body
        }
        RowLayout {
            id: slot
            Layout.fillWidth: true
            spacing: 8
        }
        ResetButton {
            field: row.resetTitle
            enabled: row.local
            hint: row.individual ? Tr.t("umbrielInput.useShared") : Tr.t("common.removeLocal")
            onClicked: row.edit(null)
        }
    }

    component Choice: Option {
        id: choice
        property var options: [[true, Tr.t("common.on")], [false, Tr.t("common.offShort")]]
        property string automatic: individual ? Tr.t("common.general") : Tr.t("common.auto")
        property bool custom: false
        Flow {
            id: choices
            Layout.fillWidth: true
            spacing: 8
            PageText {
                visible: choice.current === null
                text: choice.automatic
                height: Tokens.itemHeight + 4
            }
            Repeater {
                model: choice.options
                ActionButton {
                    required property var modelData
                    width: Math.min(implicitWidth, choices.width)
                    text: modelData[1]
                    Accessible.name: choice.title + " · " + text
                    selected: modelData[0] === choice.current
                    onClicked: if (!selected) choice.edit(modelData[0])
                }
            }
            ActionButton {
                visible: choice.custom
                text: Tr.t("umbrielInput.customCurve")
                selected: String(choice.current).startsWith("custom")
                onClicked: if (!selected) choice.edit("custom 0.2 0.0 0.5 1.0 2.0")
            }
        }
    }

    component Entry: Option {
        id: entry
        property string hint: ""
        fallback: ""
        Field {
            Layout.fillWidth: true
            Accessible.name: entry.title
            placeholderText: entry.individual && entry.current === null ? Tr.t("umbrielInput.generalSettings") : entry.hint
            text: entry.current ?? ""
            onTextEdited: entry.edit(text)
        }
    }

    component NumberField: Field {
        id: number
        required property var value
        signal submitted(real value)
        Layout.preferredWidth: 90
        font.family: Tokens.numberFont
        horizontalAlignment: TextInput.AlignRight
        selectByMouse: true
        text: value === null ? "" : String(value)
        color: acceptableInput || !text ? Tokens.text : Tokens.warning
        function restore(): void {
            text = Qt.binding(() => number.value === null ? "" : String(number.value));
        }
        onEditingFinished: {
            const parsed = Number(text.replace(",", "."));
            if (text.trim() && acceptableInput && Number.isFinite(parsed) && parsed !== value) submitted(parsed);
            restore();
        }
        onActiveFocusChanged: if (!activeFocus && !acceptableInput) restore()
        Keys.onEscapePressed: restore()
    }

    component Level: Option {
        id: level
        property real minimum: 0
        required property real maximum
        property int decimals: 0
        property string suffix: ""
        property string hint: individual ? Tr.t("common.general") : Tr.t("common.auto")
        property string axis: ""
        readonly property var amount: axis ? (current?.[axis] ?? 1) : typeof current === "number" ? current : null
        resetTitle: axis ? Tr.t("umbrielInput.scrollBothAxes") : title
        function update(amount: real): void {
            if (!axis) edit(amount);
            else edit(Object.assign({}, page.source.local(path, {}), {[axis]: amount}));
        }
        LevelSlider {
            Layout.fillWidth: true
            Layout.minimumWidth: 45
            Accessible.name: level.title
            from: level.minimum
            to: level.maximum
            stepSize: level.decimals ? 0.01 : 1
            snapMode: LevelSlider.SnapAlways
            value: level.amount ?? Math.max(0, level.minimum)
            onMoved: if (!pressed) level.update(Number(value.toFixed(level.decimals)))
            onPressedChanged: if (!pressed && value !== level.amount) level.update(Number(value.toFixed(level.decimals)))
        }
        NumberField {
            Accessible.name: level.title + " " + level.suffix
            value: level.amount
            placeholderText: level.hint
            validator: DoubleValidator {
                bottom: level.minimum
                top: level.maximum
                decimals: level.decimals
                locale: "C"
                notation: DoubleValidator.StandardNotation
            }
            onSubmitted: amount => level.update(amount)
        }
        PageText { text: level.suffix; visible: !!text }
    }

    component KeyboardCodes: Section {
        property string prefix: "input.keyboard."
        id: codes
        Entry { path: codes.prefix + "layout"; title: Tr.t("common.layouts"); hint: Tr.t("display.layoutExample") }
        Entry { path: codes.prefix + "variant"; title: Tr.t("common.variants"); hint: Tr.t("display.variantExample") }
        Entry { path: codes.prefix + "model"; title: Tr.t("common.modelKeyboard"); hint: Tr.t("display.keyboardModel") }
        Note { text: Tr.t("umbrielInput.specifyPlaceLayoutsWithout") }
    }
    component RepeatKeys: Section {
        id: repeatKeys
        property string prefix: "input.keyboard."
        Level { path: repeatKeys.prefix + "repeat_delay"; title: Tr.t("common.delay"); maximum: 10000; fallback: 600; suffix: Tr.t("common.milliseconds") }
        Level { path: repeatKeys.prefix + "repeat_rate"; title: Tr.t("common.repeatRate"); maximum: 1000; fallback: 25 }
    }

    Section {
        spacing: 16
        visible: page.tab === 0
        SettingsGroup {
            heading: Tr.t("common.layoutsXkb")
            icon: "keyboard"
            UmbrielInputLayouts { source: page.source; link: page.link }
            ActionButton {
                id: advanced
                text: Tr.t("umbrielInput.xkb")
                trailingGlyph: selected ? "up" : "down"
                onClicked: selected = !selected
            }
            KeyboardCodes { visible: advanced.selected }
            Choice {
                path: "input.keyboard.track_layout"
                title: Tr.t("common.rememberLayout")
                fallback: "global"
                options: [["global", Tr.t("common.global")], ["window", Tr.t("common.perWindow")]]
            }
        }
        SettingsGroup {
            heading: Tr.t("common.switchLayouts")
            icon: "keyboard"
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [["win_space_toggle", "Super + Space"], ["alt_shift_toggle", "Alt + Shift"],
                        ["ctrl_shift_toggle", "Ctrl + Shift"], ["caps_toggle", "Caps Lock"], ["shifts_toggle", Tr.t("umbrielInput.shiftsToggle")]]
                    ActionButton {
                        required property var modelData
                        readonly property string shortcut: "grp:" + modelData[0]
                        readonly property var values: xkb.current.split(",").map(s => s.trim()).filter(Boolean)
                        text: modelData[1]
                        selected: values.includes(shortcut)
                        onClicked: {
                            const keep = values.filter(s => selected ? s !== shortcut : !s.startsWith("grp:"));
                            if (!selected) keep.push(shortcut);
                            xkb.edit(keep.join(","));
                        }
                    }
                }
            }
            Entry { id: xkb; path: "input.keyboard.options"; title: Tr.t("common.xkb"); hint: "grp:win_space_toggle,compose:ralt" }
            Note { text: Tr.t("umbrielInput.againRemoveShortcutXkbSpecify") }
        }
        SettingsGroup {
            heading: Tr.t("common.autoRepeat")
            icon: "history"
            description: Tr.t("umbrielInput.disableSpecify0")
            RepeatKeys {}
        }
        SettingsGroup {
            heading: Tr.t("common.startup")
            icon: "keyboard"
            Choice { path: "input.keyboard.numlock_toggle"; title: Tr.t("common.enableNumlock"); fallback: false }
        }
        SettingsGroup {
            heading: Tr.t("common.accessAppsX11")
            icon: "shield"
            Choice { id: x11; path: "input.x11_input_allow"; title: Tr.t("umbrielInput.allowInputWithout"); fallback: false }
            Note {
                text: Tr.t("umbrielInput.appX11WithoutConfirmation")
                color: x11.current ? Tokens.warning : Tokens.muted
            }
        }
    }

    component Pointer: Section {
        id: pointer
        required property string prefix
        Level {
            path: pointer.prefix + "sensitivity"
            title: Tr.t("common.sensitivity")
            minimum: -1
            maximum: 1
            decimals: 4
            fallback: pointer.prefix === "input.mouse." ? 0 : null
        }
        Choice {
            id: accel
            path: pointer.prefix + "accel_profile"
            title: Tr.t("umbrielInput.acceleration")
            options: [["flat", Tr.t("common.flat")], ["adaptive", Tr.t("umbrielInput.adaptive")]]
            custom: true
        }
        Entry {
            visible: activeFocus || (!!accel.current && !["flat", "adaptive"].includes(accel.current))
            path: accel.path
            title: Tr.t("umbrielInput.curveLibinput")
            hint: Tr.t("display.customExample")
        }
        Choice { path: pointer.prefix + "left_handed"; title: Tr.t("common.leftHanded") }
        Choice { path: pointer.prefix + "natural_scroll"; title: Tr.t("common.naturalScroll") }
    }

    component Scrolling: Section {
        id: scroll
        required property string prefix
        readonly property string path: prefix + "scroll_factor"
        readonly property var factor: page.source.get(path, 1)
        readonly property bool separate: typeof factor === "object"
        RowLayout {
            Layout.fillWidth: true
            PageText { Layout.fillWidth: true; text: Tr.t("umbrielInput.scrollSpeed"); font.pixelSize: Tokens.body; color: Tokens.text }
            ActionButton {
                text: Tr.t("umbrielInput.general")
                selected: !scroll.separate
                onClicked: if (!selected) page.source.set(scroll.path, scroll.factor.vertical ?? scroll.factor.horizontal ?? 1)
            }
            ActionButton {
                text: Tr.t("umbrielInput.byAxis")
                selected: scroll.separate
                onClicked: if (!selected) page.source.set(scroll.path, {horizontal: scroll.factor, vertical: scroll.factor})
            }
        }
        Level {
            visible: !scroll.separate
            path: scroll.path
            title: Tr.t("umbrielInput.multiplier")
            minimum: 0.1
            maximum: 10
            decimals: 4
            fallback: 1
        }
        Repeater {
            model: scroll.separate ? [["vertical", Tr.t("common.vertical")], ["horizontal", Tr.t("common.horizontal")]] : []
            Level {
                required property var modelData
                path: scroll.path
                axis: modelData[0]
                title: modelData[1]
                minimum: 0.1
                maximum: 10
                decimals: 4
            }
        }
    }

    component ScrollButton: Section {
        id: buttons
        required property string prefix
        Choice {
            path: buttons.prefix + "scroll_button"
            title: Tr.t("umbrielInput.scroll")
            automatic: individual ? Tr.t("common.general") : Tr.t("umbrielInput.withoutButtons")
            options: [["MouseMiddle", Tr.t("common.middle")], ["MouseLeft", Tr.t("common.left")], ["MouseRight", Tr.t("common.right")],
                      ["MouseBack", Tr.t("common.back")], ["MouseForward", Tr.t("common.forward")]]
        }
        Choice {
            path: buttons.prefix + "scroll_button_lock"
            title: Tr.t("umbrielInput.enableWithout")
            fallback: false
        }
    }

    Section {
        spacing: 16
        visible: page.tab === 1
        SettingsGroup {
            heading: Tr.t("common.pointer")
            icon: "mouse"
            Pointer { prefix: "input.mouse." }
            Choice { path: "input.middle_click_paste"; title: Tr.t("umbrielInput.shiftInsert"); fallback: true }
        }
        SettingsGroup {
            heading: Tr.t("common.mouseScroll")
            icon: "mouse"
            Scrolling { prefix: "input.mouse." }
            ScrollButton { prefix: "input.mouse." }
        }
        SettingsGroup {
            heading: Tr.t("common.focusWindows")
            icon: "window"
            Choice {
                path: "input.focus.follows_mouse"
                title: Tr.t("common.focus")
                fallback: "off"
                options: [["off", Tr.t("common.no")], ["sloppy", Tr.t("common.hover")], ["always", Tr.t("common.always")]]
            }
            Level {
                path: "input.focus.follows_mouse_max_scroll"
                title: Tr.t("umbrielInput.scrollScreen")
                maximum: 100
                decimals: 4
                hint: Tr.t("umbrielInput.without")
            }
            Choice { path: "input.focus.hover_raises"; title: Tr.t("common.raiseOnHover"); fallback: true }
            Level { path: "input.focus.hover_raise_delay_ms"; title: Tr.t("umbrielInput.delay"); maximum: 10000; fallback: 0; suffix: Tr.t("common.milliseconds") }
            Choice { path: "input.focus.refocus_raises"; title: Tr.t("common.raiseOnFocus"); fallback: true }
        }
        SettingsGroup {
            heading: Tr.t("common.cursorUmbriel")
            icon: "input"
            Entry { path: "input.cursor.theme"; title: Tr.t("umbrielInput.themeXcursor"); hint: Tr.t("common.systemFeminine") }
            Level { path: "input.cursor.size"; title: Tr.t("common.size"); minimum: 1; maximum: 512; fallback: 24; suffix: "px" }
            Choice { path: "input.cursor.hardware_cursor"; title: Tr.t("common.hardwareCursor"); fallback: true }
            Choice { path: "input.cursor.follows_focus"; title: Tr.t("umbrielInput.keyboard"); fallback: false }
            Choice { path: "input.cursor.warp_on_open"; title: Tr.t("umbrielInput.newActiveWindow"); fallback: false }
            Choice { path: "input.cursor.hide_on_touch"; title: Tr.t("umbrielInput.hideScreen"); fallback: true }
            Choice { path: "input.cursor.hide_when_typing"; title: Tr.t("common.hideText"); fallback: false }
            Level { path: "input.cursor.hide_timeout_ms"; title: Tr.t("umbrielInput.hide0"); maximum: 3600000; fallback: 0; suffix: Tr.t("common.milliseconds") }
        }
        SettingsGroup {
            heading: Tr.t("common.controls")
            icon: "window"
            Choice { path: "input.client_window_drag"; title: Tr.t("umbrielInput.allowAppsWindows"); fallback: true }
            Choice { path: "input.tiled_edge_resize"; title: Tr.t("common.resizeTiles"); fallback: false }
            Choice {
                path: "input.window_drag_toggle"
                title: Tr.t("umbrielInput.button")
                fallback: "none"
                options: [["none", Tr.t("umbrielInput.none")], ["floating", Tr.t("common.floatingMode")], ["pinned", Tr.t("umbrielInput.pinned")]]
            }
            Choice {
                path: "input.mod_right_double_click"
                title: Tr.t("umbrielInput.mod")
                fallback: "none"
                options: [["none", Tr.t("umbrielInput.none")], ["maximize", Tr.t("common.maximized")]]
            }
        }
    }

    component Taps: Section {
        id: taps
        required property string prefix
        Choice { path: taps.prefix + "tap"; title: Tr.t("common.tapToClick"); fallback: true }
        Choice { path: taps.prefix + "tap_and_drag"; title: Tr.t("umbrielInput.drag") }
        Choice {
            path: taps.prefix + "drag_lock"
            title: Tr.t("common.dragLock")
            options: [["off", Tr.t("common.no")], ["timeout", Tr.t("umbrielInput.timeout")], ["sticky", Tr.t("umbrielInput.sticky")]]
        }
        Choice {
            path: taps.prefix + "tap_button_map"
            title: Tr.t("umbrielInput.value123")
            options: [["left_right_middle", Tr.t("common.leftRightMiddle")], ["left_middle_right", Tr.t("common.leftMiddleRight")]]
        }
        Choice {
            path: taps.prefix + "click_method"
            title: Tr.t("common.press")
            options: [["button_areas", Tr.t("umbrielInput.buttonAreas")], ["clickfinger", Tr.t("common.clickfinger")]]
        }
        Choice { path: taps.prefix + "disable_while_typing"; title: Tr.t("common.disableText") }
        Choice {
            path: taps.prefix + "scroll_method"
            title: Tr.t("common.scrollMethod")
            options: [["two_finger", Tr.t("common.twoFinger")], ["edge", Tr.t("common.edge")], ["none", Tr.t("common.offShort")]]
        }
    }
    Section {
        spacing: 16
        visible: page.tab === 2
        SettingsGroup {
            heading: Tr.t("common.touchPanel")
            icon: "touchpad"
            Choice { path: "input.touchpad.enabled"; title: Tr.t("umbrielInput.enableTouchpad"); fallback: true }
            Choice { path: "input.touchpad.disable_on_external_mouse"; title: Tr.t("common.disableOnConnect") }
            Pointer { prefix: "input.touchpad." }
        }
        SettingsGroup {
            heading: Tr.t("common.touchAndScroll")
            icon: "touchpad"
            Taps { prefix: "input.touchpad." }
            Scrolling { prefix: "input.touchpad." }
        }
        SettingsGroup {
            heading: Tr.t("common.touchscreen")
            icon: "monitor"
            Choice { path: "input.touch.enabled"; title: Tr.t("umbrielInput.screen"); fallback: true }
            Entry { path: "input.touch.map_to_output"; title: Tr.t("common.monitor"); hint: Tr.t("umbrielInput.exampleEdp1") }
        }
        SettingsGroup {
            heading: Tr.t("common.graphicsTablet")
            icon: "touchpad"
            Choice { path: "input.tablet.enabled"; title: Tr.t("umbrielInput.enable"); fallback: true }
            Choice { path: "input.tablet.left_handed"; title: Tr.t("common.leftHanded"); fallback: false }
            Choice { path: "input.tablet.map_to_focused_window"; title: Tr.t("umbrielInput.windows"); fallback: false }
            Choice { path: "input.tablet.map_to_focused_output"; title: Tr.t("umbrielInput.monitor"); fallback: false }
            Entry { path: "input.tablet.map_to_output"; title: Tr.t("common.monitor"); hint: Tr.t("common.exampleDp1") }
            Note { text: Tr.t("umbrielInput.activeWindow") }
            Option {
                id: matrix
                path: "input.tablet.calibration_matrix"
                title: Tr.t("common.calibrationMatrix")
                fallback: [1, 0, 0, 0, 1, 0]
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    Repeater {
                        model: 6
                        NumberField {
                            required property int index
                            Layout.fillWidth: true
                            Accessible.name: matrix.title + " · " + (index + 1)
                            value: matrix.current[index]
                            validator: DoubleValidator { locale: "C" }
                            onSubmitted: amount => {
                                const values = matrix.current.slice();
                                values[index] = amount;
                                matrix.edit(values);
                            }
                        }
                    }
                }
            }
        }
    }

    Section {
        spacing: 16
        visible: page.tab === 3
        Note { text: Tr.t("umbrielInput.fourActionsGesturesActiveApp") }
        Repeater {
            model: [["three_finger", Tr.t("common.threeFinger"), ["workspaces", "workspaces", "workspaces", "workspaces"]],
                    ["four_finger", Tr.t("common.fourFinger"), ["overview", "overview_spread", "none", "none"]]]
            SettingsGroup {
                id: gesture
                required property var modelData
                heading: modelData[1]
                icon: "touchpad"
                Repeater {
                    model: [["up", Tr.t("common.up")], ["down", Tr.t("common.down")], ["left", Tr.t("umbrielInput.left")], ["right", Tr.t("umbrielInput.right")]]
                    Choice {
                        required property var modelData
                        required property int index
                        path: "input.touchpad.gestures." + gesture.modelData[0] + "." + modelData[0]
                        title: modelData[1]
                        fallback: gesture.modelData[2][index]
                        options: [["none", Tr.t("common.offShort")], ["workspaces", Tr.t("umbrielInput.workspaces")], ["overview", Tr.t("common.desktopOverview")], ["overview_spread", Tr.t("common.overviewSpread")]]
                    }
                }
            }
        }
        SettingsGroup {
            heading: Tr.t("common.dragScreen")
            icon: "workspace"
            Choice { path: "input.drag_edge_scroll.enabled"; title: Tr.t("umbrielInput.edgeScroll"); fallback: true }
            Level { path: "input.drag_edge_scroll.trigger_zone"; title: Tr.t("umbrielInput.width"); minimum: 1; maximum: 1000; fallback: 30; suffix: "px" }
            Level { path: "input.drag_edge_scroll.delay_ms"; title: Tr.t("common.delay"); maximum: 10000; fallback: 100; suffix: Tr.t("common.milliseconds") }
            Level { path: "input.drag_edge_scroll.max_speed"; title: Tr.t("common.maxSpeed"); minimum: 1; maximum: 100000; fallback: 1500; decimals: 4; suffix: Tr.t("umbrielInput.pixelsPerSecond") }
        }
    }

    SettingsGroup {
        id: devices
        visible: page.tab !== 3
        heading: Tr.t("umbrielInput.devices")
        icon: "input"
        readonly property var local: page.source.local("input.device", [])
        readonly property var included: page.source.inherited("input.device", [])
        property string selected: ""
        readonly property int index: local.findIndex(item => item.name === selected)
        readonly property var rule: local[index] ?? ({})
        readonly property string candidate: nameField.text.trim()
        readonly property bool duplicate: local.concat(included).some(item => item.name === candidate)

        function change(key: string, value: var): void {
            if (index < 0) return;
            const copy = Object.assign({}, rule);
            if (value === null) delete copy[key];
            else copy[key] = value;
            if (key === "scroll_button" && value !== null) delete copy.scroll_method;
            if (key === "scroll_method" && value !== null) delete copy.scroll_button;
            const rows = local.slice();
            rows[index] = copy;
            page.source.set("input.device", rows);
        }
        description: Tr.t("umbrielInput.enterNameLibinputListDevices")
        Note {
            visible: devices.included.length > 0
            text: Tr.t("umbrielInput.rulesFilesOnly") + devices.included.map(item => item.name).join(", ")
        }
        Flow {
            id: rules
            Layout.fillWidth: true
            visible: devices.local.length > 0
            spacing: 6
            Repeater {
                model: devices.local.length
                ActionButton {
                    required property int index
                    width: Math.min(implicitWidth, rules.width)
                    text: devices.local[index]?.name ?? ""
                    selected: devices.index === index
                    onClicked: devices.selected = selected ? "" : text
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: nameField
                Layout.fillWidth: true
                placeholderText: Tr.t("umbrielInput.nameDevices")
                Accessible.name: placeholderText
                onAccepted: if (add.enabled) add.click()
            }
            ActionButton {
                id: add
                text: Tr.t("common.add")
                leadingGlyph: "plus"
                enabled: !!devices.candidate && !devices.duplicate
                onClicked: {
                    devices.selected = devices.candidate;
                    page.source.set("input.device", devices.local.concat([{name: devices.selected}]));
                    nameField.clear();
                }
            }
        }
        Note { visible: !!devices.candidate && devices.duplicate; text: Tr.t("umbrielInput.deviceConfigured"); color: Tokens.warning }
        Loader {
            active: devices.index >= 0 && devices.visible
            Layout.fillWidth: true
            sourceComponent: Section {
                RowLayout {
                    Layout.fillWidth: true
                    Note { text: devices.selected; color: Tokens.accent }
                    ActionButton {
                        text: Tr.t("common.deleteRule")
                        leadingGlyph: "trash"
                        onClicked: {
                            const rows = devices.local.slice();
                            rows.splice(devices.index, 1);
                            if (rows.length) page.source.set("input.device", rows);
                            else page.source.reset("input.device");
                            devices.selected = "";
                        }
                    }
                }
                Choice { path: "device.enabled"; title: Tr.t("umbrielInput.deviceEnabled") }
                KeyboardCodes { visible: page.tab === 0; prefix: "device." }
                Entry { visible: page.tab === 0; path: "device.options"; title: Tr.t("common.xkb") }
                RepeatKeys { visible: page.tab === 0; prefix: "device." }
                Pointer { visible: page.tab !== 0; prefix: "device." }
                ScrollButton { visible: page.tab === 1; prefix: "device." }
                Taps { visible: page.tab === 2; prefix: "device." }
            }
        }
    }
}
