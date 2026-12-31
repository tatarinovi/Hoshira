pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    required property CoreLink link
    property int tab: 0
    property var draft: ({})
    readonly property bool dirty: Object.keys(draft).length > 0
    readonly property var values: Object.assign({}, source.value ?? {}, draft)
    readonly property var accel: [["",Tr.t("common.auto")],["flat",Tr.t("inputDevices.flat")],["adaptive",Tr.t("inputDevices.adaptive")]]
    readonly property bool writable: link.ready && !link.needsUpdate
    spacing: 16
    function setValue(field: string, value: var): void {
        const patch = Object.assign({}, draft);
        if (value === source.value[field]) delete patch[field];
        else patch[field] = value;
        draft = patch;
    }
    PresetFile {
        id: source
        section: "input"
        executable: page.link.umbriel ? "" : page.executable
        onAccepted: page.draft = ({})
    }
    RowLayout {
        visible: !page.link.umbriel
        PageText {
            Layout.fillWidth: true
            text: page.dirty ? Tr.t("common.exists") : source.feedback || "cfg/input.kdl"
            color: page.dirty || source.feedback ? Tokens.accent : Tokens.muted
        }
        ActionButton { text: page.dirty ? Tr.t("common.reset") : Tr.t("common.refresh"); enabled: !source.busy; onClicked: source.refresh() }
        ActionButton { text: Tr.t("common.apply"); enabled: page.dirty && !source.busy; selected: enabled; onClicked: source.save(page.draft) }
    }
    PageText { visible: !page.link.umbriel && !!text; Layout.fillWidth: true; text: source.issue; color: Tokens.warning; wrapMode: Text.Wrap }
    RowLayout {
        visible: !page.link.umbriel
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [Tr.t("common.keyboard"),Tr.t("common.mouse"),Tr.t("common.touchpad"),Tr.t("common.gestures")]
            ActionButton {
                required property string modelData
                required property int index
                text: modelData
                Layout.preferredWidth: 1
                selected: page.tab === index
                Layout.fillWidth: true
                onClicked: page.tab = index
            }
        }
    }
    component Option: PresetText {
        required property string field
        current: page.values[field] ?? ""
        original: source.value?.[field] ?? ""
        onEdited: value => page.setValue(field,value)
    }
    component Toggle: SettingToggle {
        required property string field
        current: !!page.values[field]
        resetValue: !!source.value?.[field]
        resetHint: Tr.t("common.asInFile")
        onEdited: value => page.setValue(field,value)
    }
    component Level: SettingRange {
        required property string field
        current: page.values[field] ?? minimum
        resetValue: source.value?.[field] ?? minimum
        resetHint: Tr.t("common.asInFile")
        onEdited: value => page.setValue(field,Number(value.toFixed(2)))
    }
    component Modes: PresetChoice {
        required property string field
        current: page.values[field] ?? ""
        original: source.value?.[field] ?? ""
        onEdited: value => page.setValue(field,value)
    }
    component Note: PageText { Layout.fillWidth: true; wrapMode: Text.Wrap }
    ColumnLayout {
        visible: !page.link.umbriel && !!source.value
        enabled: !source.busy
        Layout.fillWidth: true
        spacing: 16
        ColumnLayout {
            visible: page.tab === 0
            Layout.fillWidth: true
            spacing: 16
            SettingsGroup {
                heading: Tr.t("common.layoutsXkb")
                icon: "keyboard"
                description: Tr.t("inputDevices.until")
                Option { field: "layouts"; title: Tr.t("common.layouts"); hint: Tr.t("display.layoutExample") }
                Option { field: "variants"; title: Tr.t("common.variants"); hint: Tr.t("inputDevices.exampleIntl") }
                Modes { field: "track"; title: Tr.t("common.rememberLayout"); choices: [["global",Tr.t("common.global")],["window",Tr.t("common.perWindow")]] }
            }
            SettingsGroup {
                heading: Tr.t("common.switchLayouts")
                icon: "keyboard"
                Flow {
                    spacing: 8
                    Layout.fillWidth: true
                    Repeater {
                        model: [["win_space_toggle","Super + Space"],["alt_shift_toggle","Alt + Shift"],["ctrl_shift_toggle","Ctrl + Shift"]]
                        ActionButton {
                            id: preset
                            required property var modelData
                            readonly property string option: "grp:" + modelData[0]
                            text: modelData[1]
                            selected: (page.values.options ?? "").split(",").includes(option)
                            onClicked: {
                                const rest = (page.values.options ?? "").split(",").filter(v => !!v && !v.startsWith("grp:"));
                                if (!selected) rest.push(option);
                                page.setValue("options",rest.join(","));
                            }
                        }
                    }
                }
                Option { field: "options"; title: Tr.t("common.xkb"); hint: Tr.t("display.groupToggle") }
            }
            SettingsGroup {
                heading: Tr.t("common.autoRepeat")
                icon: "history"
                Level { field: "repeat_delay"; title: Tr.t("common.delay"); minimum: 100; maximum: 2000; step: 10; suffix: Tr.t("common.millisecondsSuffix") }
                Level { field: "repeat_rate"; title: Tr.t("common.repeatRate"); minimum: 0; maximum: 100 }
            }
            SettingsGroup {
                heading: Tr.t("common.switchDesktops")
                icon: "workspace"
                Toggle { field: "workspace_back"; text: Tr.t("common.selectionPrevious") }
            }
        }
        ColumnLayout {
            visible: page.tab === 1
            Layout.fillWidth: true
            spacing: 16
            SettingsGroup {
                heading: Tr.t("common.pointer")
                icon: "mouse"
                Level { field: "mouse_speed"; title: Tr.t("common.speed"); minimum: -1; maximum: 1; step: 0.1 }
                Modes { field: "mouse_accel"; title: Tr.t("inputDevices.motion"); choices: page.accel }
                Toggle { field: "pointer_focus"; text: Tr.t("common.focus") }
                Toggle { field: "mouse_natural"; text: Tr.t("common.naturalScroll") }
                Toggle { field: "left_handed"; text: Tr.t("inputDevices.changeButtons") }
            }
        }
        ColumnLayout {
            visible: page.tab === 2
            Layout.fillWidth: true
            spacing: 16
            SettingsGroup {
                heading: Tr.t("common.touchPanel")
                icon: "touchpad"
                Level { field: "pad_speed"; title: Tr.t("common.speed"); minimum: -1; maximum: 1; step: 0.1 }
                Modes { field: "pad_accel"; title: Tr.t("inputDevices.motion"); choices: page.accel }
                Toggle { field: "pad_typing"; text: Tr.t("common.disableText") }
                Toggle { field: "pad_external"; text: Tr.t("common.disableOnConnect") }
            }
            SettingsGroup {
                heading: Tr.t("common.touchAndScroll")
                icon: "touchpad"
                Toggle { field: "tap"; text: Tr.t("common.tapToClick") }
                Toggle { field: "pad_lock"; text: Tr.t("common.dragLock"); enabled: !!page.values.tap }
                Toggle { field: "pad_natural"; text: Tr.t("common.naturalScroll") }
                Modes { field: "pad_click"; title: Tr.t("common.press"); choices: [["",Tr.t("common.auto")],["clickfinger",Tr.t("inputDevices.clickfinger")],["button-areas",Tr.t("inputDevices.buttonAreas")]] }
                Modes { field: "pad_scroll"; title: Tr.t("common.scroll"); choices: [["",Tr.t("common.auto")],["two-finger",Tr.t("inputDevices.twoFinger")],["edge",Tr.t("inputDevices.edge")],["no-scroll",Tr.t("common.offShort")]] }
            }
        }
        ColumnLayout {
            visible: page.tab === 3
            Layout.fillWidth: true
            spacing: 16
            SettingsGroup {
                heading: Tr.t("inputDevices.gesturesAppsOverview")
                icon: "input"
                Level { field: "pad_pinch"; title: Tr.t("inputDevices.pinchSensitivity"); minimum: 0.1; maximum: 3; step: 0.1 }
                Toggle { field: "corners_off"; text: Tr.t("inputDevices.disableActiveCornersScreen") }
            }
            SettingsGroup {
                heading: Tr.t("common.dragScreen")
                icon: "workspace"
                description: Tr.t("inputDevices.delay")
                Level { field: "scroll_delay"; title: Tr.t("common.scroll"); minimum: 0; maximum: 1000; step: 10; suffix: Tr.t("common.millisecondsSuffix") }
                Level { field: "workspace_delay"; title: Tr.t("common.switchDesktop"); minimum: 0; maximum: 1000; step: 10; suffix: Tr.t("common.millisecondsSuffix") }
            }
        }
    }
    SettingsGroup {
        objectName: "switcherSettings"
        visible: page.tab === 0
        heading: Tr.t("common.switcherWindowsAltTab")
        icon: "keyboard"
        enabled: page.writable
        description: !page.link.hasWindowPreviews ? Tr.t("inputDevices.thumbnailsUnavailable")
            : Tr.t("inputDevices.hoshira")
        SettingChoices {
            visible: page.link.hasWindowPreviews
            title: Tr.t("inputDevices.size")
            options: [[75, Tr.t("inputDevices.small")], [100, Tr.t("inputDevices.regular")], [125, Tr.t("inputDevices.large")]]
            current: page.link.preferences.switcher?.thumbnail_scale ?? 100
            initial: 100
            onChosen: value => page.link.setOption("switcher", {thumbnail_scale: value})
        }
        SettingToggle {
            text: Tr.t("inputDevices.onlyWindowsCurrent")
            current: page.link.preferences.switcher?.current_workspace_only ?? false
            resetValue: false
            onEdited: state => page.link.setOption("switcher", {current_workspace_only: state})
        }
    }
    SettingsGroup {
        visible: page.tab === 1
        heading: Tr.t("inputDevices.cursorHoshira")
        icon: "mouse"
        SettingToggle {
            objectName: "cursorMotionBlur"
            text: Tr.t("common.cursorTrail")
            current: page.link.preferences.cursor_motion_blur ?? true
            resetValue: true
            enabled: page.writable
            onEdited: state => page.link.setOption("cursor_motion_blur", state)
        }
        Note {
            visible: !page.link.umbriel
            text: Tr.t("inputDevices.captureOnlyCursorMode")
            color: Tokens.muted
        }
    }
    MagnifierSettings {
        visible: page.tab === 1 && page.link.hasMagnifier
        link: page.link
    }
}
