pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    Layout.fillWidth: true
    enabled: source.ready && !source.busy
    spacing: 12

    readonly property var outputs: source.get("output", {})
    readonly property var monitors: [
        ...Object.keys(outputs),
        ...Quickshell.screens.map(s => s.name),
        ...(link?.desktop?.workspaces ?? []).map(w => w.output),
        ...rules.map(r => r.home_output ?? r.output)
    ].filter((name, i, all) => name && all.findIndex(n => n?.toLowerCase() === name.toLowerCase()) === i)
    readonly property var local: source.local("workspace", [])
    readonly property var inherited: source.inherited("workspace", [])
    readonly property bool masked: source.has("workspace") && !local.length
    readonly property var rules: source.get("workspace", [])

    function listedOn(name: string): string {
        if (!name) return "";
        return Object.keys(outputs).find(key => {
            const names = outputs[key].workspaces;
            return Array.isArray(names) && names.includes(name);
        }) ?? "";
    }
    function positionLimit(output: string): int {
        const key = Object.keys(outputs).find(n => n.toLowerCase() === output.toLowerCase());
        const inventory = outputs[key]?.workspaces;
        if (Array.isArray(inventory)) return inventory.length;
        return typeof inventory === "number" ? inventory : 64;
    }
    function change(path: string, value: var, fallback: var): void {
        if (value === source.inherited(path, fallback)) source.reset(path);
        else source.set(path, value);
    }
    function replaceLocal(rows: var): void {
        // Пустой массив стирает и правила include. При удалении последней строки
        // снимаем локальное дополнение, сохраняя подключённые столы.
        if (rows.length) source.set("workspace", rows);
        else source.reset("workspace");
    }
    function describe(rule: var): string {
        const parts = [];
        if (rule.name) {
            parts.push(rule.home_output || listedOn(rule.name) || "Автоматически");
            if (rule.persistent === false) parts.push("по запросу");
            if (rule.order !== undefined) parts.push("порядок " + rule.order);
        } else parts.push(rule.output || "Все мониторы");
        const mode = editor.layouts.find(pair => pair[0] === rule.layout?.mode);
        if (mode) parts.push(mode[1]);
        if (rule.layout?.gap !== undefined) parts.push("зазор " + rule.layout.gap);
        return parts.join(" · ");
    }

    SettingsGroup {
        heading: "Именованные столы и правила"
        icon: "workspace"
        description: "Стол с именем доступен на любом мониторе. Правило по номеру меняет раскладку в указанной позиции и не создаёт стол."
        PageText {
            visible: page.inherited.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.masked ? "Правила подключённых файлов отключены пустым списком. Добавление первой записи вернёт их."
                : "Из подключённых файлов · только чтение"
        }
        Repeater {
            model: page.masked ? [] : page.inherited
            UmbrielStartupRow {
                entries: page.inherited
                readOnly: true
                title: modelData.name ?? "Позиция " + modelData.index
                detail: page.describe(modelData)
            }
        }
        ActionButton {
            visible: page.masked
            text: "Снять пустой список"
            onClicked: page.source.reset("workspace")
        }
        PageText {
            visible: page.local.length && page.inherited.length
            text: "В основном файле"
        }
        ColumnLayout {
            visible: !editor.visible
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: page.local
                UmbrielStartupRow {
                    entries: page.local
                    title: modelData.name ?? "Позиция " + modelData.index
                    detail: page.describe(modelData)
                    onEdit: editor.open(index, !!modelData.name)
                    onChanged: values => page.replaceLocal(values)
                }
            }
            PageText {
                visible: page.local.length > 1
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Стрелки меняют порядок записей в файле. Указанный в правиле порядок имеет приоритет."
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    text: "Добавить стол"
                    selected: true
                    leadingGlyph: "plus"
                    onClicked: editor.open(-1, true)
                }
                ActionButton { text: "Правило по номеру"; onClicked: editor.open(-1, false) }
            }
        }
        UmbrielStartupRule {
            id: editor
            objectName: "umbrielWorkspaceRule"
            local: page.local
            inherited: page.inherited
            monitors: page.monitors
            listedOutput: page.listedOn(name)
            limit: page.positionLimit(output)
            onAccepted: rows => page.replaceLocal(rows)
        }
    }

    UmbrielStartupOutput {
        objectName: "umbrielWorkspaceOutput"
        enabled: !editor.visible
        source: page.source
        monitors: page.monitors
        rules: page.rules
        listedOutput: page.listedOn(name)
    }

    SettingsGroup {
        heading: "Переключение столов"
        enabled: !editor.visible
        icon: "workspace"
        SettingToggle {
            readonly property string path: "workspaces.back_and_forth"
            text: "Повторный выбор возвращает на предыдущий стол"
            current: page.source.get(path, false)
            resetValue: page.source.inherited(path, false)
            resetHint: "Снять локальную настройку"
            onEdited: state => page.change(path, state, false)
        }
        SettingToggle {
            readonly property string path: "workspaces.empty_above"
            text: "Оставлять пустой стол и в начале динамического списка"
            current: page.source.get(path, false)
            resetValue: page.source.inherited(path, false)
            resetHint: "Снять локальную настройку"
            onEdited: state => page.change(path, state, false)
        }
        SettingChoices {
            readonly property string path: "workspaces.cross_output_switch"
            title: "Если стол на другом мониторе"
            options: [["focus", "Перейти туда"], ["pull", "Перенести стол сюда"]]
            current: page.source.get(path, "focus")
            initial: page.source.inherited(path, "focus")
            onChosen: value => page.change(path, value, "focus")
        }
    }
}
