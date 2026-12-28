pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    spacing: 16
    SettingsGroup {
        heading: "Лаунчер и трей"
        icon: "search"
        SettingToggle {
            text: "Открывать лаунчер на недавних приложениях"
            current: !!page.prefs.recent_first
            onEdited: state => page.link.setOption("recent_first",state)
        }
        SettingToggle {
            text: "Всегда показывать пассивные значки трея"
            current: !!page.prefs.tray_all
            onEdited: state => page.link.setOption("tray_all",state)
        }
    }
    SettingsGroup {
        heading: "Приложения"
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
}
