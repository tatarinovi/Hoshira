pragma ComponentBehavior: Bound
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
        heading: "Панель задач"
        icon: "window"
        SettingRange {
            title: "Максимальная ширина кнопки приложения"
            minimum: 90; maximum: 260; suffix: " px"
            current: page.prefs.task_width ?? 174
            resetValue: 174
            onEdited: number => page.link.setOption("task_width",Math.round(number))
        }
        SettingToggle {
            text: "Приложения только с текущего рабочего стола"
            current: !!page.prefs.current_workspace_only
            onEdited: state => page.link.setOption("current_workspace_only",state)
        }
    }
    SettingsGroup {
        heading: "Системный трей"
        icon: "panels"
        description: page.trayIds.length ? "Скрытые приложения продолжат работать" : "В трее пока нет значков"
        SettingToggle {
            text: "Всегда показывать пассивные значки трея"
            current: !!page.prefs.tray_all
            onEdited: state => page.link.setOption("tray_all",state)
        }
        Repeater {
            model: page.trayIds
            SettingToggle {
                required property string modelData
                text: "Скрыть · " + (page.entries.find(it => it.id === modelData)?.title || modelData)
                current: page.hidden.includes(modelData)
                onEdited: state => page.link.setOption("hidden_tray",state ? page.hidden.concat([modelData]) : page.hidden.filter(id => id !== modelData))
            }
        }
    }
}
