pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    Layout.fillWidth: true
    spacing: 16

    // Leave defaults in the included profile so future changes still propagate.
    function write(key: string, value: var, fallback: var): void {
        if (value === source.inherited(key, fallback)) source.reset(key);
        else source.set(key, value);
    }

    component Flag: SettingToggle {
        required property string configKey
        property bool fallback: true
        objectName: configKey
        current: page.source.get(configKey, fallback)
        resetValue: page.source.inherited(configKey, fallback)
        onEdited: state => page.write(configKey, state, fallback)
    }

    component Speed: SettingRange {
        required property string configKey
        objectName: configKey
        current: page.source.get(configKey, 1)
        resetValue: page.source.inherited(configKey, 1)
        minimum: 0.1
        maximum: 10
        step: 0.1
        suffix: "×"
        onEdited: value => page.write(configKey, Number(value.toFixed(1)), 1)
    }

    UmbrielOverviewCorners { source: page.source }

    SettingsGroup {
        heading: Tr.t("common.overviewWorkspaces")
        icon: "workspace"
        SettingRange {
            title: Tr.t("umbrielOverview.scaleWorkspaces")
            objectName: "overview.zoom"
            current: page.source.get(objectName, 0.5) * 100
            resetValue: page.source.inherited(objectName, 0.5) * 100
            minimum: 10
            maximum: 75
            step: 1
            suffix: " %"
            onEdited: value => page.write(objectName, value / 100, 0.5)
        }
        Flag { text: Tr.t("common.blurBackground"); configKey: "overview.background_blur" }
        Flag { text: Tr.t("umbrielOverview.showWallpaper"); configKey: "overview.workspace_wallpaper" }
        Flag { text: Tr.t("common.titlesWindows"); configKey: "overview.titles" }
        Flag { text: Tr.t("umbrielOverview.buttonsWindows"); configKey: "overview.close_buttons" }
    }

    SettingsGroup {
        heading: Tr.t("umbrielOverview.overviewNavigation")
        icon: "input"
        Flag { text: Tr.t("umbrielOverview.windowsKeys"); configKey: "overview.shortcuts"; id: badges }
        PresetText {
            id: keys
            visible: badges.current
            readonly property string key: "overview.shortcut_keys"
            readonly property string standard: "1234567890"
            readonly property string normalized: current.toLowerCase()
            objectName: key
            title: Tr.t("umbrielOverview.keys")
            current: page.source.get(key, standard)
            original: page.source.inherited(key, standard)
            hint: standard
            onEdited: value => page.write(key, value, standard)
        }
        PageText {
            visible: keys.visible && (!/^[!-~]{2,}$/.test(keys.current)
                || keys.normalized.split("").some((key, index) => keys.normalized.indexOf(key) !== index))
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("umbrielOverview.enterAsciiWithout")
            color: Tokens.warning
        }
        Flag { text: Tr.t("umbrielOverview.overview"); configKey: "overview.right_button_pan"; fallback: false }
        Speed { title: Tr.t("umbrielOverview.horizontalScroll"); configKey: "overview.scroll_factor_horizontal" }
        Speed { title: Tr.t("umbrielOverview.verticalScroll"); configKey: "overview.scroll_factor_vertical" }
    }

    SettingsGroup {
        heading: Tr.t("common.overviewSpread")
        icon: "window"
        description: Tr.t("umbrielOverview.spreadWindows")
        Flag { text: Tr.t("umbrielOverview.showWindowsWorkspaces"); configKey: "overview.spread.all_workspaces" }
        Flag { text: Tr.t("umbrielOverview.windowsScreen"); configKey: "overview.spread.all_outputs" }
        Flag { text: Tr.t("umbrielOverview.showWorkspaces"); configKey: "overview.spread.workspace_strip" }
    }

    SettingsGroup {
        heading: Tr.t("common.windowsLaunch")
        icon: "home"
        Flag { text: Tr.t("umbrielOverview.showShortcutsKeys"); configKey: "general.show_cheatsheet" }
        Flag { text: Tr.t("umbrielOverview.chats"); configKey: "general.attach_modal_dialogs" }
        Flag { text: Tr.t("umbrielOverview.windowsApps"); configKey: "general.honor_restored_maximize"; fallback: false }
        Flag { text: Tr.t("umbrielOverview.allowAppsFocusWithoutActions"); configKey: "general.focus_on_activate"; fallback: false }
    }

    SettingsGroup {
        heading: Tr.t("umbrielOverview.screen")
        icon: "shield"
        description: Tr.t("umbrielOverview.onlyWindowsMonitor")
        SettingToggle {
            objectName: "screencast.disable_dynamic_confirmation"
            text: Tr.t("common.confirmSourceSwitch")
            current: !page.source.get(objectName, false)
            resetValue: !page.source.inherited(objectName, false)
            onEdited: state => page.write(objectName, !state, false)
        }
    }

    SettingsGroup {
        heading: Tr.t("common.appsX11")
        icon: "monitor"
        description: Tr.t("umbrielOverview.monitorParametersXwayland")
        Flag { id: x11; text: Tr.t("umbrielOverview.xwaylandAppsX11"); configKey: "general.xwayland" }
        Flag {
            visible: x11.current
            text: Tr.t("umbrielOverview.resolution")
            configKey: "general.xwayland_native_resolution"
            fallback: false
        }
        Flag {
            visible: x11.current
            text: Tr.t("umbrielOverview.scaleXsettings")
            configKey: "general.xwayland_xsettings"
        }
        SettingChoices {
            visible: x11.current
            readonly property string key: "general.xwayland_primary_output"
            readonly property var names: Quickshell.screens.map(screen => screen.name).filter(name => !!name)
            title: Tr.t("umbrielOverview.primaryMonitorX11")
            objectName: key
            options: [["", Tr.t("common.automatic")]].concat(names.map(name => [name, name]),
                current && !names.includes(current) ? [[current, current]] : [])
            current: page.source.get(key, "")
            initial: page.source.inherited(key, "")
            onChosen: value => page.write(key, value, "")
        }
    }

    SettingsGroup {
        heading: Tr.t("umbrielOverview.syncNvidia")
        icon: "monitor"
        Flag { text: Tr.t("common.nvidia"); configKey: "general.nvidia_sync_workaround" }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("umbrielOverview.withoutSyncTryDisable")
        }
    }
}
