pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../services"
import "../design"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var prefs: link.preferences
    spacing: 16
    SettingsGroup {
        heading: "Часы и дата"
        icon: "clock"
        SettingToggle {
            text: "12-часовой формат"
            current: !!page.prefs.clock_12h
            onEdited: state => page.link.setOption("clock_12h",state)
        }
        SettingToggle {
            text: "Показывать секунды"
            current: page.link.showSeconds
            onEdited: state => page.link.send({v:1, op:"set", key:"show_seconds", value:state})
        }
        SettingChoices {
            title: "Формат даты"
            options: [["short","27 дек."],["weekday","вс, 27 дек."],["numeric","27.12"],["iso","2026-12-27"]]
            current: page.prefs.date_format ?? "short"
            onChosen: value => page.link.setOption("date_format",value)
        }
    }
    SettingsGroup {
        heading: "Погода"
        icon: "cloud"
        description: "Open-Meteo получает название и координаты города. Очистите поле, чтобы отключить прогноз."
        RowLayout {
            Field {
                id: city
                Layout.fillWidth:true
                placeholderText: "Город"
                Accessible.name: placeholderText
                maximumLength:80
                text:page.prefs.weather_city ?? ""
                onAccepted: if (save.enabled) save.click()
            }
            ActionButton {
                id: save
                text:"Применить"
                enabled:city.text.trim() !== (page.prefs.weather_city ?? "")
                onClicked:page.link.setOption("weather_city",city.text.trim())
            }
            ResetButton {
                field:"Город"
                enabled:!!page.prefs.weather_city
                onClicked:page.link.setOption("weather_city","")
            }
        }
    }
    CalendarControls { link: page.link; Layout.fillWidth: true }
}
