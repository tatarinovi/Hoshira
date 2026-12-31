pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "UmbrielAdvancedModel.js" as Model
import "UmbrielAdvancedLabels.js" as Labels

ColumnLayout {
    id: editor
    required property var source
    required property var link
    required property var field
    required property var address
    required property var row
    required property int rowIndex
    required property bool included
    signal navigate(string path)
    Layout.fillWidth: true
    spacing: Tokens.gap

    readonly property var opt: field.opt
    // The name selector may briefly be empty when switching schema entries.
    // An empty path denotes the entire document, never an editable value.
    readonly property bool addressed: address.length === field.parts.length && address.length > 0
    readonly property var snapshot: addressed ? Model.read(source, address, field.array, row)
                                             : {value: null, local: false, inherited: null}
    readonly property var value: snapshot.value ?? opt.default ?? null
    readonly property var modes: Model.variants(opt.type)
    readonly property string actual: Model.variant(opt.type, value)
    property string requested: ""
    readonly property string mode: requested || actual
    readonly property bool list: mode.endsWith("_array")
    readonly property var fixedList: Model.tuple(opt)
    readonly property var values: Array.isArray(value) ? value : fixedList ?? (actual === "string" && list ? [value] : [])
    readonly property bool multipleChoice: mode === "enum_array" || (opt.type === "string_array" && !!opt.values)
    readonly property string identity: JSON.stringify([address, rowIndex, included])
    onIdentityChanged: requested = ""

    function write(next: var): void {
        if (addressed && !included && source.ready && !source.busy)
            Model.write(source, address, field.array, rowIndex, next);
    }
    function summary(item: var): string {
        if (item === true || item === false) return item ? "Включено" : "Выключено";
        if (item === "") return "Пустая строка";
        if (Array.isArray(item)) return item.length ? item.join("  ·  ") : "Пустой список";
        if (item && typeof item === "object")
            return Object.keys(item).map(key => Labels.title(key) + " — " + summary(item[key])).join("  ·  ");
        return String(item);
    }
    function modeLabel(kind: string): string {
        return ({"string": "Текст", "int": "Число", "enum": "Вариант", "table": "По полям",
                 "float": "Общий", "string_array": "Список", "enum_array": "Несколько"})[kind] || kind;
    }
    function move(i: int, delta: int): void {
        const next = values.slice();
        next.splice(i + delta, 0, next.splice(i, 1)[0]);
        write(next);
    }
    function replace(i: int, nextValue: var): void {
        const next = values.slice();
        next[i] = nextValue;
        write(next);
    }

    PageText {
        Layout.fillWidth: true
        font.family: Tokens.monoFont
        wrapMode: Text.WrapAnywhere
        text: editor.address.map((part, i) => {
            if (editor.field.array.length === i + 1) return part + "[" + editor.rowIndex + "]";
            return editor.field.names.includes(i) ? JSON.stringify(part) : part;
        }).join(".")
    }
    RowLayout {
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: editor.snapshot.local && !editor.included ? Tokens.accent : Tokens.muted
            text: editor.included ? "Задано в подключённом файле · только просмотр" : editor.snapshot.local ? "В текущем файле"
                : editor.snapshot.inherited !== null ? "Наследуется из подключённого файла"
                : editor.snapshot.value !== null ? "Общее значение" : editor.value !== null ? "По умолчанию" : "Не задано"
        }
        ActionButton {
            visible: !editor.included && editor.snapshot.local
            text: editor.snapshot.inherited !== null ? "Наследовать" : "Убрать значение"
            leadingGlyph: "reset"
            onClicked: { editor.requested = ""; editor.write(undefined); }
        }
        ActionButton {
            visible: !editor.included && !editor.snapshot.local && editor.value !== null && editor.mode === editor.actual
            text: "Задать локально"
            onClicked: editor.write(JSON.parse(JSON.stringify(editor.value)))
        }
    }
    PageText {
        Layout.fillWidth: true
        visible: editor.snapshot.local && editor.snapshot.inherited !== null && !editor.included
        wrapMode: Text.Wrap
        text: "Из подключённых файлов  ·  " + editor.summary(editor.snapshot.inherited)
    }
    PageText {
        Layout.fillWidth: true
        text: editor.field.kind + (editor.opt.min !== undefined ? "  ·  от " + editor.opt.min + " до " + editor.opt.max : "")
              + (editor.field.tip ? "\n" + editor.field.tip : "")
        wrapMode: Text.Wrap
    }
    RowLayout {
        visible: editor.modes.length > 1 && !editor.included
        Repeater {
            model: editor.modes.length > 1 ? editor.modes : []
            ActionButton {
                required property string modelData
                Layout.fillWidth: true
                text: editor.modeLabel(modelData)
                selected: editor.mode === modelData
                onClicked: editor.requested = modelData
            }
        }
    }
    PageText {
        visible: editor.mode !== editor.actual && editor.value !== null
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Tokens.warning
        text: "Сейчас задано «" + editor.summary(editor.value) + "». Изменение заменит прежнюю форму значения."
    }

    component Entry: ColumnLayout {
        id: entry
        required property string kind
        required property var current
        required property string caption
        property bool adding: false
        signal edited(var next)
        readonly property bool numeric: kind === "float" || kind === "int"
        readonly property var parsed: Model.parse(editor.opt, kind, box.text)
        readonly property string shown: current == null || typeof current === "object" ? "" : String(current)
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: 2
        function step(delta: int): void {
            const amount = kind === "int" ? 1 : 0.1;
            const n = Number(current ?? editor.opt.min ?? 0) + amount * delta;
            const next = Math.max(editor.opt.min ?? -Infinity, Math.min(editor.opt.max ?? Infinity, Math.round(n * 1e10) / 1e10));
            box.draft = null;
            edited(next);
        }
        function append(): void {
            if (!adding || !box.text.length || parsed === null) return;
            edited(parsed);
            box.draft = null;
            box.clear();
        }
        RowLayout {
            Rectangle {
                visible: entry.kind === "color"
                implicitWidth: 30
                implicitHeight: 30
                radius: 15
                border.color: Tokens.divider
                color: entry.kind === "color" && entry.parsed !== null ? box.text.slice(0, 7) : "transparent"
            }
            ActionButton {
                visible: entry.numeric && !entry.adding
                text: "−"
                Accessible.name: "Уменьшить · " + entry.caption
                enabled: entry.current === null || editor.opt.min === undefined || (typeof entry.current === "number" && entry.current > editor.opt.min)
                onClicked: entry.step(-1)
            }
            Field {
                id: box
                property var draft: null
                objectName: entry.adding ? "umbrielAdvancedAppend" : "umbrielAdvancedInput"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Accessible.name: entry.caption
                placeholderText: entry.adding ? "Новый элемент" : entry.kind === "color" ? "#RRGGBBAA" : entry.caption
                text: draft ?? entry.shown
                font.family: entry.numeric ? Tokens.numberFont : Tokens.uiFont
                color: draft !== null && entry.parsed === null ? Tokens.warning : Tokens.text
                onTextEdited: {
                    draft = text;
                    if (!entry.adding && entry.parsed !== null) entry.edited(entry.parsed);
                }
                onAccepted: if (entry.adding) entry.append()
                onActiveFocusChanged: if (!activeFocus && !entry.adding) draft = null
                Keys.onEscapePressed: draft = null
                Connections {
                    target: editor
                    function onIdentityChanged() { box.draft = null; }
                }
            }
            ActionButton {
                visible: entry.numeric && !entry.adding
                text: "+"
                Accessible.name: "Увеличить · " + entry.caption
                enabled: entry.current === null || editor.opt.max === undefined || (typeof entry.current === "number" && entry.current < editor.opt.max)
                onClicked: entry.step(1)
            }
            ActionButton {
                visible: entry.adding
                text: "Добавить"
                enabled: !!box.text.length && entry.parsed !== null
                onClicked: entry.append()
            }
            ActionButton {
                visible: entry.kind === "string" && !entry.adding && entry.current === null
                text: "Пустая строка"
                onClicked: entry.edited("")
            }
        }
        PageText {
            color: Tokens.warning
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: box.draft !== null && entry.parsed === null
            text: entry.kind === "color" ? "Нужно 6 или 8 цифр HEX после #." : "Укажите допустимое число. Черновик не изменён."
        }
    }

    RowLayout {
        visible: editor.mode === "bool"
        enabled: !editor.included
        QuickSwitch {
            objectName: "umbrielAdvancedToggle"
            Accessible.name: editor.field.name
            checkedState: editor.value === true
            onClicked: editor.write(!checkedState)
        }
        PageText { text: editor.value === null ? "Не задано" : editor.summary(editor.value) }
        ActionButton {
            visible: editor.value === null
            text: "Задать «Выкл.»"
            onClicked: editor.write(false)
        }
    }

    Flow {
        id: choices
        Layout.fillWidth: true
        enabled: !editor.included
        spacing: 5
        visible: !!editor.opt.values && (editor.mode === "enum" || editor.mode === "string" || editor.multipleChoice)
        Repeater {
            model: choices.visible ? editor.opt.values : []
            ActionButton {
                id: choice
                required property string modelData
                text: Labels.choice(modelData)
                width: Math.min(implicitWidth, choices.width)
                Accessible.name: text + " · " + modelData
                selected: editor.multipleChoice ? editor.values.includes(modelData) : editor.value === modelData
                Hint { showing: choice.hovered || choice.visualFocus; text: choice.modelData }
                onClicked: {
                    if (!editor.multipleChoice) editor.write(modelData);
                    else if (selected) editor.write(editor.values.filter(v => v !== modelData));
                    else editor.write(editor.values.concat([modelData]));
                }
            }
        }
    }

    Repeater {
        model: ["string", "int", "float", "color"].includes(editor.mode) ? [editor.mode] : []
        Entry {
            required property string modelData
            kind: modelData
            caption: editor.field.name
            enabled: !editor.included
            current: editor.mode === editor.actual ? editor.value : null
            onEdited: next => editor.write(next)
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: editor.mode === "table"
        PageText {
            Layout.fillWidth: true
            visible: editor.actual === "table"
            wrapMode: Text.Wrap
            text: editor.summary(editor.value)
        }
        Flow {
            id: subfields
            Layout.fillWidth: true
            spacing: 5
            Repeater {
                model: editor.mode === "table" ? editor.source.schema.filter(o => o.path.startsWith(editor.opt.path + ".")) : []
                ActionButton {
                    required property var modelData
                    width: Math.min(implicitWidth, subfields.width)
                    text: Labels.title(modelData.path)
                    onClicked: editor.navigate(modelData.path)
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        enabled: !editor.included
        visible: editor.list
        Repeater {
            model: editor.list ? editor.values.length : 0
            RowLayout {
                id: element
                required property int index
                PageText {
                    text: editor.opt.format === "bezier" ? ["X₁", "Y₁", "X₂", "Y₂"][element.index]
                        : editor.opt.type === "int_array" ? ["X", "Y"][element.index] : String(element.index + 1)
                }
                PageText {
                    visible: editor.multipleChoice
                    Layout.fillWidth: true
                    text: Labels.choice(editor.values[element.index] ?? "")
                }
                Entry {
                    visible: !editor.multipleChoice
                    kind: editor.mode.split("_")[0]
                    caption: editor.field.name + " · " + (element.index + 1)
                    current: editor.values[element.index] ?? null
                    onEdited: next => editor.replace(element.index, next)
                }
                ActionButton {
                    visible: !editor.fixedList
                    text: "↑"
                    enabled: element.index > 0
                    Accessible.name: "Поднять элемент " + (element.index + 1)
                    onClicked: editor.move(element.index, -1)
                }
                ActionButton {
                    visible: !editor.fixedList
                    text: "↓"
                    enabled: element.index + 1 < editor.values.length
                    Accessible.name: "Опустить элемент " + (element.index + 1)
                    onClicked: editor.move(element.index, 1)
                }
                ActionButton {
                    visible: !editor.fixedList
                    text: "Удалить"
                    Accessible.name: "Удалить элемент " + (element.index + 1)
                    onClicked: editor.write(editor.values.filter((_, i) => i !== element.index))
                }
            }
        }
        Entry {
            visible: !editor.fixedList && !editor.multipleChoice
            adding: true
            current: null
            kind: editor.mode.split("_")[0]
            caption: editor.field.name + " · новый элемент"
            onEdited: next => editor.write(editor.values.concat([next]))
        }
        ActionButton {
            visible: editor.value === null || !Array.isArray(editor.value)
            text: editor.fixedList ? "Задать эти значения" : "Задать пустой список"
            onClicked: editor.write(editor.fixedList ?? [])
        }
        PageText {
            visible: Array.isArray(editor.value) && !editor.value.length
            text: "Пустой список"
        }
    }
}
