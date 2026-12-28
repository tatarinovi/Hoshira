pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "RuleInfo.js" as Info

ColumnLayout {
    id: form
    required property var values
    required property var original
    required property var spaces
    required property var monitors
    required property string caption
    required property bool advanced
    signal edited(var patch)
    Layout.fillWidth: true
    spacing: 10

    SettingsGroup {
        heading: "Условия"
        icon: "rules"
        RowLayout {
            Layout.fillWidth: true
            PageText {
                Layout.fillWidth: true
                text: !form.values.app ? (form.values.title ? "Окна с подходящим заголовком" : "Любое приложение")
                : (form.values.title ? "По заголовку · " : "Все окна · ") + (Info.literal(form.values.app) || form.values.app)
            }
            ActionButton {
                text: "Уточнить"
                trailingGlyph: form.advanced ? "up" : "down"
                onClicked: form.advanced = !form.advanced
            }
        }
        SettingToggle {
            visible: !!form.caption && !!form.values.app
            text: "Только с заголовком «" + form.caption + "»"
            current: form.values.title === Info.exact(form.caption)
            onEdited: state => form.edited({title:state ? Info.exact(form.caption) : ""})
        }
        ColumnLayout {
            visible: form.advanced
            Layout.fillWidth: true
            PresetText {
                title: "ID приложения"
                hint: "^firefox$"
                current: form.values.app
                original: form.original.app ?? ""
                onEdited: value => form.edited({app:value})
            }
            PresetText {
                title: "Заголовок"
                hint: "Фрагмент названия"
                current: form.values.title
                original: form.original.title ?? ""
                onEdited: value => form.edited({title:value})
            }
            PageText { Layout.fillWidth: true; wrapMode: Text.Wrap; text: "Оба поля поддерживают регулярные выражения. Окно должно соответствовать всем заполненным условиям." }
        }
    }
    SettingsGroup {
        heading: "Размещение"
        icon: "monitor"
        SettingChoices {
            title: "Рабочий стол"
            options: [["","Автоматически"],...form.spaces.map(s => [s.name,s.name])]
            current: form.values.workspace
            initial: form.original.workspace ?? ""
            onChosen: name => form.edited(name ? {workspace:name,output:""} : {workspace:""})
        }
        PageText {
            visible: !form.spaces.length || !!form.values.workspace
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            readonly property var desk: form.spaces.find(s => s.name === form.values.workspace)
            text: !form.values.workspace ? "Именованные столы можно создать в «Рабочих столах»."
                : !desk ? "Стол «" + form.values.workspace + "» отсутствует в конфигурации."
                : desk.output ? "Монитор стола · " + desk.output : "Монитор выбирает композитор."
        }
        SettingChoices {
            visible: !form.values.workspace
            title: "Монитор"
            options: [["","Автоматически"],...form.monitors.map(name => [name,name])]
            current: form.values.output
            initial: form.original.output ?? ""
            onChosen: name => form.edited(name ? {output:name,workspace:""} : {output:""})
        }
        SettingChoices {
            title: "Режим открытия"
            options: [["auto","Наследовать"],["column","В колонке"],["floating","Плавающее"],["maximized","Развернуть"],["fullscreen","Во весь экран"]]
            current: Info.mode(form.values)
            initial: Info.mode(form.original)
            onChosen: name => form.edited(name === initial
                ? {floating:form.original.floating ?? null,fullscreen:form.original.fullscreen ?? null,maximized:form.original.maximized ?? null}
                : Info.setMode(name))
        }
    }
    component Adjustment: RowLayout {
        id: level
        required property string title
        required property string field
        required property real limit
        required property real factor
        required property string unit
        required property real fallback
        Layout.fillWidth: true
        readonly property bool active: form.values[field] != null
        readonly property real current: (form.values[field] ?? fallback)*factor
        PageText { Layout.preferredWidth: 134; Layout.minimumWidth: 90; text: level.title; color: Tokens.text }
        LevelSlider {
            id: slider
            visible: level.active
            Layout.fillWidth: true
            Accessible.name: level.title
            from: 0
            to: Math.max(level.limit,(form.original[level.field] ?? 0)*level.factor)
            stepSize: 1
            snapMode: LevelSlider.SnapAlways
            value: level.current
            onMoved: if (!pressed) form.edited({[level.field]:value/level.factor})
            onPressedChanged: if (!pressed && value !== level.current) form.edited({[level.field]:value/level.factor})
        }
        PageText {
            visible: level.active
            Layout.preferredWidth: 58
            horizontalAlignment: Text.AlignHCenter
            text: Math.round(slider.value) + level.unit
            color: Tokens.accent
        }
        ActionButton {
            Layout.fillWidth: !level.active
            text: level.active ? "Авто" : "Задать значение"
            Accessible.name: level.title + " · " + text
            onClicked: form.edited({[level.field]:level.active ? null : form.original[level.field] ?? level.fallback})
        }
        ResetButton {
            field: level.title
            enabled: form.values[level.field] !== (form.original[level.field] ?? null)
            hint: "Как в файле"
            onClicked: form.edited({[level.field]:form.original[level.field] ?? null})
        }
    }
    SettingsGroup {
        heading: "Оформление"
        icon: "palette"
        Adjustment { title: "Скругление"; field: "radius"; factor: 1; limit: 48; unit: " px"; fallback: 12 }
        SettingChoices {
            title: "Обрезать по форме"
            options: [[null,"Наследовать"],[true,"Да"],[false,"Нет"]]
            current: form.values.clip
            initial: form.original.clip ?? null
            onChosen: value => form.edited({clip:value})
        }
        Adjustment { title: "Непрозрачность"; field: "opacity"; factor: 100; limit: 100; unit: " %"; fallback: 1 }
    }
}
