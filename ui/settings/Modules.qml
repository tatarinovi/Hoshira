pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        heading: Tr.t("modules.clockDate")
        icon: "clock"
        SettingToggle {
            text: Tr.t("common.value12Format")
            current: !!page.prefs.clock_12h
            onEdited: state => page.link.setOption("clock_12h",state)
        }
        SettingToggle {
            text: Tr.t("common.showSeconds")
            current: page.link.showSeconds
            onEdited: state => page.link.send({v:1, op:"set", key:"show_seconds", value:state})
        }
        SettingChoices {
            title: Tr.t("common.dateFormat")
            options: [["short",Tr.t("common.dateSample")],["weekday",Tr.t("modules.weekday")],["numeric","27.12"],["iso","2026-12-27"]]
            current: page.prefs.date_format ?? "short"
            onChosen: value => page.link.setOption("date_format",value)
        }
    }
    SettingsGroup {
        heading: Tr.t("common.weather")
        icon: "cloud"
        description: Tr.t("modules.openMeteoNameCityField")
        RowLayout {
            Field {
                id: city
                Layout.fillWidth:true
                placeholderText: Tr.t("common.city")
                Accessible.name: placeholderText
                maximumLength:80
                text:page.prefs.weather_city ?? ""
                onAccepted: if (save.enabled) save.click()
            }
            ActionButton {
                id: save
                text:Tr.t("common.apply")
                enabled:city.text.trim() !== (page.prefs.weather_city ?? "")
                onClicked:page.link.setOption("weather_city",city.text.trim())
            }
            ResetButton {
                field:Tr.t("common.city")
                enabled:!!page.prefs.weather_city
                onClicked:page.link.setOption("weather_city","")
            }
        }
    }
    CalendarControls { link: page.link; Layout.fillWidth: true }
}
