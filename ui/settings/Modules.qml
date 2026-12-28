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
    property int tab: 0
    RowLayout {
        spacing: 6
        ActionButton {
            text: "Общие"
            leadingGlyph: "modules"
            selected: page.tab === 0
            onClicked: page.tab = 0
        }
        ActionButton {
            objectName: "usageTab"
            text: "Лимиты ИИ"
            leadingGlyph: "ai_usage"
            selected: page.tab === 1
            onClicked: page.tab = 1
        }
    }
    Loader {
        Layout.fillWidth: true
        active: page.tab === 1
        visible: active
        sourceComponent: AiUsageSettings { link: page.link }
    }
    SettingsGroup {
        visible: page.tab === 0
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
        visible: page.tab === 0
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
        visible: page.tab === 0
        heading: "Скриншотер"
        icon: "capture"
        description: page.prefs.shot_color ? "Новые снимки используют выбранный цвет." : "Цвет разметки следует за системным акцентом."
        SettingChoices {
            title: "Толщина разметки"
            current: page.prefs.shot_weight ?? 3
            options: [[3,"3 px"],[5,"5 px"],[8,"8 px"]]
            onChosen: value => page.link.setOption("shot_weight",value)
        }
        PaletteRow {
            title: "Цвет разметки"
            current: page.prefs.shot_color || String(Tokens.accent)
            colors: ["#ffffff","#15151a","#ff565e","#ffc252","#47da94","#62aeff"]
            resetColor: ""
            isDefault: !page.prefs.shot_color
            onChosen: hex => page.link.setOption("shot_color",hex)
        }
    }
    SettingsGroup {
        visible: page.tab === 0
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
        visible: page.tab === 0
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
    SettingsGroup {
        visible: page.tab === 0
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
    GameSettings { visible: page.tab === 0; link: page.link }
    SettingsGroup {
        visible: page.tab === 0
        heading: "Запись экрана"
        icon: "record"
        description: "Сжатие создаёт отдельную копию. Оригинал остаётся на диске."
        RowLayout {
            Layout.fillWidth: true
            PageText { Layout.fillWidth: true; text: "Лимит вложения, МБ" }
            Field {
                id: limit
                Accessible.name: "Лимит вложения, МБ"
                Layout.preferredWidth: 90
                maximumLength: 4
                validator: IntValidator { bottom: 1; top: 2000 }
                text: String(page.prefs.attachment_limit_mb ?? 20)
                color: acceptableInput ? Tokens.text : Tokens.warning
                onEditingFinished: {
                    if (acceptableInput && Number(text) !== page.prefs.attachment_limit_mb)
                        page.link.setOption("attachment_limit_mb", Number(text));
                    text = Qt.binding(() => String(page.prefs.attachment_limit_mb ?? 20));
                }
            }
            ResetButton {
                field: "Лимит вложения"
                enabled: (page.prefs.attachment_limit_mb ?? 20) !== 20
                onClicked: page.link.setOption("attachment_limit_mb", 20)
            }
        }
    }
    CalendarControls { visible: page.tab === 0; link: page.link }
    SettingsGroup {
        visible: page.tab === 0
        heading: "Буфер обмена"
        icon: "clipboard"
        description: "До 50 записей в памяти. После перезапуска оболочки запись возобновится с пустой историей."
        SettingToggle {
            text: "Записывать историю"
            current: !!page.prefs.clipboard_history
            onEdited: state => page.link.setOption("clipboard_history", state)
        }
    }
}
