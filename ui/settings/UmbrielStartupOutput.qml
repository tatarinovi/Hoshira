pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

SettingsGroup {
    id: group
    required property var source
    required property var monitors
    required property var rules
    required property string listedOutput
    heading: "Столы на мониторе"
    icon: "monitor"
    description: "Выберите монитор или введите разъём либо полное имя из umbriel outputs."

    property string selectedOutput: ""
    readonly property string output: selectedOutput || monitors[0] || ""
    readonly property var inventory: output ? source.get(path("workspaces"), "dynamic") : "dynamic"
    readonly property var names: Array.isArray(inventory) ? inventory : []
    readonly property string mode: Array.isArray(inventory) ? "list" : typeof inventory === "number" ? "fixed" : inventory
    readonly property bool dynamicOnly: !!output && source.inherited(path("min_workspaces"), 0) > 0
    readonly property int lastPosition: Math.max(1, ...rules.filter(r =>
        r.index && r.output && r.output.toLowerCase() === output.toLowerCase()).map(r => r.index))
    readonly property string name: input.text
    property int editing: -1
    property bool creating: false
    readonly property string problem: {
        if (!name.trim()) return "";
        if (names.some((n, i) => i !== editing && n === name)) return "Имя уже в списке.";
        if (listedOutput && listedOutput !== output) return "Имя занято на мониторе " + listedOutput + ".";
        const home = rules.find(r => r.name === name)?.home_output;
        if (home && home.toLowerCase() !== output.toLowerCase()) return "В правиле стола задан другой монитор · " + home;
        return "";
    }
    function path(key: string): var { return ["output", output, key]; }
    function change(key: string, value: var, fallback: var): void {
        if (!output) return;
        if (value === source.inherited(path(key), fallback)) source.reset(path(key));
        else source.set(path(key), value);
    }
    function setInventory(value: var): void {
        const reset = value === undefined;
        if (reset) value = source.inherited(path("workspaces"), "dynamic");
        if (value !== "dynamic") {
            if (dynamicOnly) return;
            // Даже явное min_workspaces = 1 недопустимо вне динамического режима.
            if (source.has(path("min_workspaces"))) source.reset(path("min_workspaces"));
        }
        if (reset) source.reset(path("workspaces"));
        else change("workspaces", value, "dynamic");
    }
    function clearEditor(): void {
        creating = false;
        editing = -1;
        input.clear();
    }
    function applyName(): void {
        if (!enabled || !output || !name.trim() || problem || (editing < 0 && names.length >= 64)) return;
        const next = names.slice();
        next[editing < 0 ? next.length : editing] = name;
        setInventory(next);
        clearEditor();
    }
    onOutputChanged: clearEditor()
    onInventoryChanged: clearEditor()
    onEnabledChanged: if (!enabled) clearEditor()

    Flow {
        id: choices
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: group.monitors
            ActionButton {
                required property string modelData
                width: Math.min(implicitWidth, choices.width)
                text: modelData
                selected: group.output === modelData
                onClicked: group.selectedOutput = modelData
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Field {
            id: custom
            objectName: "umbrielOutputId"
            Layout.fillWidth: true
            placeholderText: group.output || "Например, DP-1"
            Accessible.name: "Другой монитор"
            onAccepted: if (text.trim()) choose.click()
        }
        ActionButton {
            id: choose
            text: "Выбрать"
            enabled: !!custom.text.trim()
            onClicked: {
                const value = custom.text.trim();
                group.selectedOutput = group.monitors.find(m => m.toLowerCase() === value.toLowerCase()) ?? value;
                custom.clear();
            }
        }
    }
    ColumnLayout {
        visible: !!group.output
        Layout.fillWidth: true
        spacing: 10
        PageText {
            heading: true
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: group.output
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["dynamic", "Динамические"], ["fixed", "Фиксированное число"],
                    ["global", "Глобальные"], ["list", "Список имён"]]
                ActionButton {
                    required property var modelData
                    text: modelData[1]
                    enabled: !group.dynamicOnly || modelData[0] === "dynamic"
                    selected: modelData[0] === (group.creating ? "list" : group.mode)
                    onClicked: {
                        if (selected) return;
                        group.clearEditor();
                        const mode = modelData[0];
                        if (mode === group.mode) return;
                        if (mode === "list") {
                            group.creating = true;
                            input.forceActiveFocus();
                        } else group.setInventory(mode === "fixed" ? group.lastPosition : mode);
                    }
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: !!text
            color: Tokens.warning
            text: group.dynamicOnly ? "В подключённом файле задан минимум столов. С ним доступен только динамический режим."
                : group.output && group.mode === "dynamic" && group.source.has(group.path("min_workspaces"))
                    ? "При смене режима локальный минимум столов будет снят."
                : group.mode === "list" && group.names.length < group.lastPosition
                    ? "Для правила по номеру нужно имён в списке: " + group.lastPosition + "."
                : ""
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: group.creating ? "Режим изменится после добавления первого имени."
                : group.mode === "list" ? "Имена задают домашний монитор и порядок. Удаление последнего имени включит глобальный режим."
                : group.mode === "global" ? "Только именованные столы. При необходимости Umbriel займёт свободное число."
                : group.mode === "fixed" ? "Заданное число позиций остаётся доступным даже без окон."
                : "В конце списка всегда есть свободный стол."
        }
        SettingRange {
            visible: !group.creating && (group.mode === "dynamic" || group.mode === "fixed")
            readonly property bool fixed: group.mode === "fixed"
            readonly property string key: fixed ? "workspaces" : "min_workspaces"
            readonly property var base: group.output ? group.source.inherited(group.path(key), 1) : 1
            title: fixed ? "Количество столов" : "Минимум столов"
            current: fixed ? group.inventory : group.output ? group.source.get(group.path(key), 1) : 1
            minimum: fixed ? group.lastPosition : 1
            maximum: 64
            resetValue: typeof base === "number" ? Math.max(base, minimum) : minimum
            onEdited: value => fixed ? group.setInventory(value) : group.change(key, value, 1)
        }
        ColumnLayout {
            visible: group.creating || group.mode === "list"
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: group.names
                UmbrielStartupRow {
                    entries: group.names
                    title: modelData
                    onChanged: values => group.setInventory(values.length ? values : "global")
                    onEdit: {
                        group.editing = index;
                        input.text = modelData;
                        input.forceActiveFocus();
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Field {
                    id: input
                    objectName: "umbrielOutputWorkspace"
                    Layout.fillWidth: true
                    placeholderText: "Имя стола"
                    Accessible.name: "Имя стола в списке монитора"
                    onAccepted: group.applyName()
                }
                ActionButton {
                    visible: group.editing >= 0 || group.creating
                    text: "Отмена"
                    onClicked: group.clearEditor()
                }
                ActionButton {
                    text: group.editing < 0 ? "Добавить имя" : "Переименовать"
                    selected: true
                    enabled: !group.problem && !!group.name.trim() && (group.editing >= 0 || group.names.length < 64)
                    onClicked: group.applyName()
                }
            }
            PageText {
                visible: !!text
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Tokens.warning
                text: group.problem || (group.names.length >= 64 ? "Не более 64 имён на монитор." : "")
            }
        }
        ActionButton {
            visible: !!group.output && group.source.has(group.path("workspaces"))
            text: "Снять локальный режим и список"
            onClicked: group.setInventory(undefined)
        }
        SettingChoices {
            title: "Направление переключения"
            options: [["vertical", "По вертикали"], ["horizontal", "По горизонтали"]]
            current: group.output ? group.source.get(group.path("workspace_axis"), "vertical") : "vertical"
            initial: group.output ? group.source.inherited(group.path("workspace_axis"), "vertical") : "vertical"
            onChosen: value => group.change("workspace_axis", value, "vertical")
        }
        SettingToggle {
            text: "Переключать по кругу"
            current: !!group.output && group.source.get(group.path("cyclic_workspaces"), false)
            resetValue: !!group.output && group.source.inherited(group.path("cyclic_workspaces"), false)
            resetHint: "Снять локальную настройку"
            onEdited: state => group.change("cyclic_workspaces", state, false)
        }
    }
}
