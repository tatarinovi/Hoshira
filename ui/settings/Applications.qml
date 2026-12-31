pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var hidden: link.preferences.hidden_tray ?? []
    readonly property var trayModel: SystemTray.items
    readonly property var entries: trayModel.values
    readonly property var trayIds: [...new Set(entries.map(it => it.id || it.title).concat(hidden))].filter(Boolean)
    readonly property var prefs: link.preferences
    spacing: 16
    SettingsGroup {
        heading: Tr.t("common.taskbar")
        icon: "window"
        SettingRange {
            title: Tr.t("common.maxWidthButtonsApps")
            minimum: 90; maximum: 260; suffix: " px"
            current: page.prefs.task_width ?? 174
            resetValue: 174
            onEdited: number => page.link.setOption("task_width",Math.round(number))
        }
        SettingToggle {
            text: Tr.t("common.appsOnlyCurrent")
            current: !!page.prefs.current_workspace_only
            onEdited: state => page.link.setOption("current_workspace_only",state)
        }
    }
    SettingsGroup {
        heading: Tr.t("common.systemTray")
        icon: "panels"
        description: page.trayIds.length ? Tr.t("applications.hiddenAppsWork") : Tr.t("applications.noTrayIcons")
        SettingToggle {
            text: Tr.t("common.alwaysShowIcons")
            current: !!page.prefs.tray_all
            onEdited: state => page.link.setOption("tray_all",state)
        }
        Repeater {
            model: page.trayIds
            SettingToggle {
                required property string modelData
                text: Tr.t("applications.hide") + (page.entries.find(it => it.id === modelData)?.title || modelData)
                current: page.hidden.includes(modelData)
                onEdited: state => page.link.setOption("hidden_tray",state ? page.hidden.concat([modelData]) : page.hidden.filter(id => id !== modelData))
            }
        }
    }
}
