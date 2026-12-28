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
        SettingChoices {
            title: "Формат даты"
            options: [["short","27 дек."],["weekday","вс, 27 дек."],["numeric","27.12"],["iso","2026-12-27"]]
            current: page.prefs.date_format ?? "short"
            onChosen: value => page.link.setOption("date_format",value)
        }
        SettingToggle {
            text: "Показывать секунды"
            current: page.link.showSeconds
            onEdited: state => page.link.send({v:1, op:"set", key:"show_seconds", value:state})
        }
    }
    SettingsGroup {
        heading: "Динамический остров"
        icon: "modules"
        SettingToggle {
            text: "Лиса следит за курсором"
            current: page.prefs.fox_tracking ?? true
            resetValue: true
            onEdited: state => page.link.setOption("fox_tracking",state)
        }
        SettingRange {
            title: "Задержка раскрытия"
            minimum: 100; maximum: 1500; step: 50; suffix: " мс"
            current: page.prefs.hover_ms ?? 400
            resetValue: 400
            onEdited: number => page.link.setOption("hover_ms",Math.round(number))
        }
    }
    SettingsGroup {
        heading: "Погода"
        icon: "cloud"
        description: "Город для острова и виджета. Название и координаты передаются Open-Meteo. Пустое поле отключает запросы."
        RowLayout {
            Field {
                id: city
                Layout.fillWidth:true
                placeholderText:"Город"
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
}
