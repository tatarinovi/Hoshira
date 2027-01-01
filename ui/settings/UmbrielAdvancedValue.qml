pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        if (item === true || item === false) return item ? Tr.t("common.enabled") : Tr.t("common.off");
        if (item === "") return Tr.t("common.emptyString");
        if (Array.isArray(item)) return item.length ? item.join("  ·  ") : Tr.t("umbrielAdvancedValue.emptyList");
        if (item && typeof item === "object")
            return Object.keys(item).map(key => Labels.title(key) + " — " + summary(item[key])).join("  ·  ");
        return String(item);
    }
    function modeLabel(kind: string): string {
        return ({"string": Tr.t("common.text"), "int": Tr.t("common.number"), "enum": Tr.t("umbrielAdvancedValue.variant"), "table": Tr.t("umbrielAdvancedValue.byField"),
                 "float": Tr.t("common.shared"), "string_array": Tr.t("umbrielAdvancedValue.list"), "enum_array": Tr.t("umbrielAdvancedValue.multiple")})[kind] || kind;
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
            text: editor.included ? Tr.t("umbrielAdvancedValue.onlyPreview") : editor.snapshot.local ? Tr.t("umbrielAdvancedValue.current")
                : editor.snapshot.inherited !== null ? Tr.t("umbrielAdvancedValue.inherited")
                : editor.snapshot.value !== null ? Tr.t("umbrielAdvancedValue.generalValue") : editor.value !== null ? Tr.t("common.defaultValue") : Tr.t("common.unset")
        }
        ActionButton {
            visible: !editor.included && editor.snapshot.local
            text: editor.snapshot.inherited !== null ? Tr.t("common.inherit") : Tr.t("umbrielAdvancedValue.removeValue")
            leadingGlyph: "reset"
            onClicked: { editor.requested = ""; editor.write(undefined); }
        }
        ActionButton {
            visible: !editor.included && !editor.snapshot.local && editor.value !== null && editor.mode === editor.actual
            text: Tr.t("umbrielAdvancedValue.local")
            onClicked: editor.write(JSON.parse(JSON.stringify(editor.value)))
        }
    }
    PageText {
        Layout.fillWidth: true
        visible: editor.snapshot.local && editor.snapshot.inherited !== null && !editor.included
        wrapMode: Text.Wrap
        text: Tr.t("common.files") + editor.summary(editor.snapshot.inherited)
    }
    PageText {
        Layout.fillWidth: true
        text: editor.field.kind + (editor.opt.min !== undefined ? Tr.t("umbrielAdvancedValue.inheritedFrom") + editor.opt.min + Tr.t("common.untilInfix") + editor.opt.max : "")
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
        text: Tr.t("umbrielAdvancedValue.now") + editor.summary(editor.value) + Tr.t("umbrielAdvancedValue.shapeValues")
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
                Accessible.name: Tr.t("umbrielAdvancedValue.decreasePrefix") + entry.caption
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
                placeholderText: entry.adding ? Tr.t("umbrielAdvancedValue.newItem") : entry.kind === "color" ? "#RRGGBBAA" : entry.caption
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
                Accessible.name: Tr.t("umbrielAdvancedValue.increasePrefix") + entry.caption
                enabled: entry.current === null || editor.opt.max === undefined || (typeof entry.current === "number" && entry.current < editor.opt.max)
                onClicked: entry.step(1)
            }
            ActionButton {
                visible: entry.adding
                text: Tr.t("common.add")
                enabled: !!box.text.length && entry.parsed !== null
                onClicked: entry.append()
            }
            ActionButton {
                visible: entry.kind === "string" && !entry.adding && entry.current === null
                text: Tr.t("common.emptyString")
                onClicked: entry.edited("")
            }
        }
        PageText {
            color: Tokens.warning
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: box.draft !== null && entry.parsed === null
            text: entry.kind === "color" ? Tr.t("umbrielAdvancedValue.need68Hex") : Tr.t("umbrielAdvancedValue.specify")
        }
    }

    RowLayout {
        visible: editor.mode === "bool"
        enabled: !editor.included
        Layout.fillWidth: true
        PageText { Layout.fillWidth: true; text: editor.value === null ? Tr.t("common.unset") : editor.summary(editor.value) }
        ActionButton {
            visible: editor.value === null
            text: Tr.t("umbrielAdvancedValue.off")
            onClicked: editor.write(false)
        }
        QuickSwitch {
            objectName: "umbrielAdvancedToggle"
            Accessible.name: editor.field.name
            checkedState: editor.value === true
            onClicked: editor.write(!checkedState)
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
                    Accessible.name: Tr.t("umbrielAdvancedValue.raiseItem") + (element.index + 1)
                    onClicked: editor.move(element.index, -1)
                }
                ActionButton {
                    visible: !editor.fixedList
                    text: "↓"
                    enabled: element.index + 1 < editor.values.length
                    Accessible.name: Tr.t("umbrielAdvancedValue.lowerItem") + (element.index + 1)
                    onClicked: editor.move(element.index, 1)
                }
                ActionButton {
                    visible: !editor.fixedList
                    text: Tr.t("common.delete")
                    Accessible.name: Tr.t("umbrielAdvancedValue.deleteItem") + (element.index + 1)
                    onClicked: editor.write(editor.values.filter((_, i) => i !== element.index))
                }
            }
        }
        Entry {
            visible: !editor.fixedList && !editor.multipleChoice
            adding: true
            current: null
            kind: editor.mode.split("_")[0]
            caption: editor.field.name + Tr.t("umbrielAdvancedValue.newItemSuffix")
            onEdited: next => editor.write(editor.values.concat([next]))
        }
        ActionButton {
            visible: editor.value === null || !Array.isArray(editor.value)
            text: editor.fixedList ? Tr.t("umbrielAdvancedValue.values") : Tr.t("umbrielAdvancedValue.setEmptyList")
            onClicked: editor.write(editor.fixedList ?? [])
        }
        PageText {
            visible: Array.isArray(editor.value) && !editor.value.length
            text: Tr.t("umbrielAdvancedValue.emptyList")
        }
    }
}
