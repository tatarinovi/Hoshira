pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

PresetList {
    id: page
    section: "rules"
    description: "Правила применяются по порядку. Для приложения и заголовка используются регулярные выражения. Размещение меняется при открытии нового окна."
    emptyText: "Правила для окон в config.kdl пока не заданы."
    defaults: ({app:"",title:"",workspace:"",radius:null,clip:null,opacity:null,floating:null,maximized:null})
    labelFor: entry => [entry.app,entry.title].filter(x=>!!x).join(" · ") || "Все окна"
    detailFor: entry => {
        const labels = [];
        if (entry.radius !== null) labels.push("Скругление " + entry.radius + " px");
        if (entry.opacity !== null) labels.push("Непрозрачность " + Math.round(100 * entry.opacity) + " %");
        if (entry.floating !== null) labels.push(entry.floating ? "Плавающее" : "В колонке");
        if (entry.maximized !== null) labels.push(entry.maximized ? "Развернуть" : "Не разворачивать");
        if (entry.workspace) labels.push(entry.workspace);
        return labels.join("  ·  ") || "Другие параметры";
    }
    component MatchField: PresetText {
        required property string field
        current: page.values[field]
        original: page.original[field]
        onEdited: value => page.setValue(field,value)
    }
    component OptionalLevel: ColumnLayout {
        id: level
        required property string title
        required property string field
        required property real limit
        required property real scaleFactor
        required property string unit
        required property real initial
        Layout.fillWidth: true
        SettingToggle {
            text: level.title
            current: page.values[level.field] !== null
            resetValue: page.original[level.field] !== null
            resetHint: "Как в файле"
            onEdited: value => page.setValue(level.field, value ? (page.original[level.field] ?? level.initial) : null)
        }
        SettingRange {
            visible: page.values[level.field] !== null
            title: level.title
            current: (page.values[level.field] ?? level.initial)*level.scaleFactor
            resetValue: (page.original[level.field] ?? level.initial)*level.scaleFactor
            resetHint: "Исходное значение"
            suffix: level.unit
            minimum: 0
            maximum: Math.max(level.limit,resetValue)
            onEdited: value => page.setValue(level.field,value/level.scaleFactor)
        }
    }
    component Option: PresetChoice {
        required property string field
        choices: [[null,"Наследовать"],[true,"Да"],[false,"Нет"]]
        current: page.values[field]
        original: page.original[field]
        onEdited: value => page.setValue(field,value)
    }
    form: ColumnLayout {
        spacing: 10
        MatchField { title: "ID приложения"; field: "app"; hint: "^firefox$" }
        MatchField { title: "Заголовок"; field: "title"; hint: "Фрагмент названия" }
        PageText {
            visible: !page.values.app && !page.values.title
            color: Tokens.warning
            text: "Без фильтра это правило действует на все окна."
        }
        MatchField { title: "Рабочий стол"; field: "workspace"; hint: "Имя существующего стола" }
        OptionalLevel { title: "Скругление"; field: "radius"; scaleFactor: 1; limit: 48; unit: " px"; initial: 12 }
        Option { title: "Обрезать по форме"; field: "clip" }
        OptionalLevel { title: "Непрозрачность"; field: "opacity"; scaleFactor: 100; limit: 100; unit: " %"; initial: 1 }
        Option { title: "Плавающее окно"; field: "floating" }
        Option { title: "Развернуть"; field: "maximized" }
    }
}
