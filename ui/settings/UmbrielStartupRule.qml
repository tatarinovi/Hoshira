pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: rule
    required property var local
    required property var inherited
    required property var monitors
    required property string listedOutput
    required property int limit
    signal accepted(var rows)
    Layout.fillWidth: true
    visible: editing !== -2
    spacing: 10

    property int editing: -2
    property bool named: true
    property int position: 1
    property bool persistent: true
    property string mode: ""
    readonly property string name: named ? label.text : ""
    readonly property string output: monitor.text.trim()
    readonly property var original: local[editing] ?? ({})
    readonly property var layouts: [["", "Наследовать"], ["scrolling", "Прокрутка"],
        ["dwindle", "Деление"], ["master", "Главное окно"], ["stacking", "Стопка"]]
    readonly property string problem: {
        if (!visible) return "";
        if (named && !name.trim()) return "Введите имя стола.";
        if (!named && position > limit) return "На этом мониторе доступно позиций: " + limit + ".";
        if (named && order.text && (!order.acceptableInput || !/^-?[0-9]+$/.test(order.text)))
            return "Порядок от −100000 до 100000.";
        if (gap.text && !gap.acceptableInput) return "Зазор от 0 до 500.";
        if (named && listedOutput && output && listedOutput.toLowerCase() !== output.toLowerCase())
            return "Стол уже назначен монитору " + listedOutput + " в списке имён.";
        const duplicate = row => named ? row.name === name
            : row.index === position && (row.output ?? "").toLowerCase() === output.toLowerCase();
        if (inherited.some(duplicate)) return "Это правило уже задано в подключённом файле.";
        if (local.some((row, i) => i !== editing && duplicate(row)))
            return named ? "Такое имя уже занято." : "Для этой позиции уже есть правило.";
        return "";
    }

    function open(index: int, byName: bool): void {
        editing = index;
        named = byName;
        label.text = original.name ?? "";
        position = original.index ?? 1;
        monitor.text = original.home_output ?? original.output ?? "";
        order.text = String(original.order ?? "");
        persistent = original.persistent ?? true;
        mode = original.layout?.mode ?? "";
        gap.text = String(original.layout?.gap ?? "");
        if (named) label.forceActiveFocus();
    }
    function accept(): void {
        if (!visible || !enabled || problem) return;
        const entry = Object.assign({}, original);
        const key = named ? "home_output" : "output";
        if (output) entry[key] = output;
        else delete entry[key];
        if (named) {
            entry.name = name;
            if (!persistent || original.persistent !== undefined) entry.persistent = persistent;
            if (order.text) entry.order = Number(order.text);
            else delete entry.order;
        } else entry.index = position;
        const layout = Object.assign({}, original.layout ?? {});
        if (mode) layout.mode = mode;
        else delete layout.mode;
        if (gap.text) layout.gap = Number(gap.text);
        else delete layout.gap;
        if (Object.keys(layout).length) entry.layout = layout;
        else delete entry.layout;
        const rows = local.slice();
        rows[editing < 0 ? rows.length : editing] = entry;
        editing = -2;
        accepted(rows);
    }
    onLocalChanged: editing = -2
    onEnabledChanged: if (!enabled) editing = -2

    PageText {
        heading: true
        text: rule.named ? "Именованный стол" : "Правило по номеру"
    }
    Field {
        id: label
        objectName: "umbrielWorkspaceName"
        Layout.fillWidth: true
        visible: rule.named
        placeholderText: "Имя стола"
        Accessible.name: placeholderText
    }
    SettingRange {
        visible: !rule.named
        title: "Позиция"
        minimum: 1
        maximum: 64
        current: rule.position
        resetValue: rule.original.index ?? 1
        onEdited: value => rule.position = value
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: rule.named ? "Домашний монитор" : "Ограничить правило монитором"
    }
    Field {
        id: monitor
        objectName: "umbrielRuleOutput"
        Layout.fillWidth: true
        placeholderText: rule.named ? rule.listedOutput || "Автоматически" : "Все мониторы"
        Accessible.name: rule.named ? "Домашний монитор" : "Монитор для правила"
    }
    Flow {
        id: list
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: ["", ...rule.monitors]
            ActionButton {
                required property string modelData
                width: Math.min(implicitWidth, list.width)
                text: modelData || (rule.named ? "Без привязки" : "Все мониторы")
                selected: modelData === rule.output
                onClicked: monitor.text = modelData
            }
        }
    }
    SettingToggle {
        visible: rule.named
        text: "Сохранять пустой стол"
        current: rule.persistent
        resetValue: rule.original.persistent ?? true
        resetHint: "Исходное значение"
        onEdited: state => rule.persistent = state
    }
    RowLayout {
        Layout.fillWidth: true
        visible: rule.named
        PageText { text: "Порядок стола"; color: Tokens.text; font.pixelSize: Tokens.body }
        Field {
            id: order
            objectName: "umbrielRuleOrder"
            Layout.fillWidth: true
            placeholderText: "Как в списке"
            Accessible.name: "Порядок стола"
            validator: IntValidator { bottom: -100000; top: 100000; locale: "C" }
        }
    }
    SettingChoices {
        title: "Расположение окон"
        options: rule.layouts
        current: rule.mode
        initial: rule.original.layout?.mode ?? ""
        onChosen: value => rule.mode = value
    }
    RowLayout {
        Layout.fillWidth: true
        PageText { text: "Зазор между окнами"; color: Tokens.text; font.pixelSize: Tokens.body }
        Field {
            id: gap
            objectName: "umbrielRuleGap"
            Layout.fillWidth: true
            placeholderText: "Наследовать"
            Accessible.name: "Зазор между окнами"
            validator: IntValidator { bottom: 0; top: 500; locale: "C" }
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: rule.problem || (rule.named && rule.editing >= 0
            ? "При переименовании отдельно проверьте список имён монитора, правила окон и сочетания клавиш." : "")
        visible: !!text
        color: rule.problem ? Tokens.warning : Tokens.muted
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        ActionButton { text: "Отмена"; onClicked: rule.editing = -2 }
        ActionButton {
            text: rule.editing < 0 ? "В список" : "Готово"
            selected: true
            enabled: !rule.problem
            onClicked: rule.accept()
        }
    }
}
