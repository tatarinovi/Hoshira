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
    required property string pickerField
    required property int pickerIndex
    signal pick(string field, int index)
    signal toggleAdvanced()
    signal toggleTitle(bool checked)
    signal edited(var patch)
    function change(field: string, index: int, patch: var): void {
        const rows = values[field].slice();
        if (patch === null) rows.splice(index,1);
        else rows[index] = Object.assign({},rows[index],patch);
        edited({[field]:rows});
    }
    Layout.fillWidth: true
    spacing: 16

    SettingsGroup {
        heading: "Условия"
        icon: "rules"
        RowLayout {
            Layout.fillWidth: true
            PageText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: form.values.matches.length > 1 || form.values.excludes.length
                    ? "Условия " + form.values.matches.length + "   ·   Исключения " + form.values.excludes.length
                    : !form.values.app ? (form.values.title ? "Окна с подходящим заголовком" : "Любое приложение")
                : (form.values.title ? "По заголовку · " : "Все окна · ") + (Info.literal(form.values.app) || form.values.app)
            }
            ActionButton {
                text: "Уточнить"
                trailingGlyph: form.advanced ? "up" : "down"
                onClicked: form.toggleAdvanced()
            }
        }
        SettingToggle {
            readonly property var chosen: form.values[form.pickerField][form.pickerIndex]
            visible: !!form.caption && !!chosen?.app
            text: "Только с заголовком «" + form.caption + "»"
            current: chosen?.title === Info.exact(form.caption)
            onEdited: state => form.toggleTitle(state)
        }
        ColumnLayout {
            visible: form.advanced
            Layout.fillWidth: true
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Достаточно одного условия со всеми совпавшими полями. Исключения важнее. Допустимы регулярные выражения."
            }
            ConditionGroup { field: "matches" }
            ConditionGroup { field: "excludes" }
        }
    }
    component ConditionGroup: ColumnLayout {
        id: group
        required property string field
        readonly property bool excluding: field === "excludes"
        readonly property var rows: form.values[field]
        Layout.fillWidth: true
        Repeater {
            model: group.rows.length
            ColumnLayout {
                id: entry
                required property int index
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    PageText {
                        Layout.fillWidth: true
                        text: group.excluding ? "Исключить" : entry.index ? "Или" : "Если"
                        color: Tokens.accent
                    }
                    ActionButton {
                        text: "Выбрать окно"
                        leadingGlyph: "shot_select"
                        onClicked: form.pick(group.field,entry.index)
                    }
                    ActionButton {
                        leadingGlyph: "trash"
                        objectName: "remove-" + group.field + entry.index
                        Accessible.name: group.excluding ? "Удалить исключение" : "Удалить условие"
                        onClicked: form.change(group.field,entry.index,null)
                    }
                }
                PresetText {
                    title: "ID приложения"
                    hint: "^firefox$"
                    current: group.rows[entry.index]?.app ?? ""
                    original: form.original[group.field]?.[entry.index]?.app ?? ""
                    onEdited: value => form.change(group.field,entry.index,{app:value})
                }
                PresetText {
                    title: "Заголовок"
                    hint: "Фрагмент названия"
                    current: group.rows[entry.index]?.title ?? ""
                    original: form.original[group.field]?.[entry.index]?.title ?? ""
                    onEdited: value => form.change(group.field,entry.index,{title:value})
                }
            }
        }
        ActionButton {
            text: group.excluding ? "Добавить исключение" : "Добавить условие"
            leadingGlyph: "plus"
            onClicked: form.change(group.field,group.rows.length,{app:"",title:""})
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
            text: !form.values.workspace ? "Задайте имена в разделе «Рабочие столы»"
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
        PageText { Layout.preferredWidth: 136; Layout.minimumWidth: 92; text: level.title; color: Tokens.text; wrapMode: Text.Wrap }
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
            Layout.preferredWidth: 60
            font.family: Tokens.numberFont
            horizontalAlignment: Text.AlignRight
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
