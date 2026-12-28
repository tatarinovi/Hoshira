pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../modules"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    signal openRules()
    property int indexEditing: -2
    property bool picking: false
    property bool removing: false
    property bool advanced: false
    property var pending: null
    property var draft: ({})
    readonly property bool dirty: indexEditing !== -2
    readonly property var original: indexEditing < 0
        ? ({command:"", shell:true, enabled:true, network:false, delay:0, workspace:"", app_id:""})
        : (startup.value?.[indexEditing] ?? {})
    readonly property var values: Object.assign({}, original, draft)
    readonly property var spaces: (desks.value ?? []).filter(row => !!row.name && !row.readonly)
    readonly property bool missing: !!values.workspace && !spaces.some(row => row.name === values.workspace)
    readonly property var chosen: application(values)
    readonly property bool fromCatalog: !!chosen && !!desktopId(values)
    readonly property bool valid: !!values.command?.trim() && !missing
    spacing: 12

    function desktopId(row: var): string {
        if (row.shell || !row.command) return "";
        try {
            const args = JSON.parse(row.command);
            if (args[0] === "gtk-launch" && typeof args[1] === "string")
                return args[1].replace(/\.desktop$/, "");
        } catch (_) {}
        return "";
    }
    function application(row: var): var {
        const id = desktopId(row) || row.app_id;
        return id && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(id) : null;
    }
    function commandLabel(row: var): string {
        if (row.readonly) return row.description;
        if (!row.shell) {
            try { return JSON.parse(row.command).join(" "); } catch (_) {}
        }
        return row.command;
    }
    function finish(): void {
        indexEditing = -2;
        picking = false;
        removing = false;
        advanced = false;
        draft = {};
        search.clear();
    }
    function openEntry(index: int, workspace: string, revision = ""): void {
        if (!startup.value) {
            pending = {index, workspace, revision};
            return;
        }
        const row = startup.value[index];
        if (index >= 0 && (!row || row.readonly || (revision && revision !== startup.revision))) {
            startup.issue = "Список изменился. Выберите запись заново.";
            return;
        }
        finish();
        startup.issue = "";
        startup.feedback = "";
        indexEditing = index;
        if (index < 0) {
            picking = true;
            if (workspace) draft = {workspace};
            search.forceActiveFocus();
        }
    }
    function choose(app: var): void {
        if (app) {
            draft = Object.assign({}, draft, {shell:false, command:JSON.stringify(["gtk-launch", app.id + ".desktop"]), app_id:app.id});
        }
        picking = false;
        search.clear();
    }
    function change(key: string, value: var): void {
        const patch = Object.assign({}, draft);
        if (value === original[key]) delete patch[key];
        else patch[key] = value;
        if (key === "command" || key === "shell") {
            const id = desktopId(Object.assign({}, original, patch));
            if (id === (original.app_id ?? "")) delete patch.app_id;
            else patch.app_id = id;
        }
        draft = patch;
        removing = false;
    }
    PresetFile {
        id: startup
        section: "autostart"
        executable: page.executable
        onAccepted: {
            const request = page.pending;
            page.pending = null;
            if (page.dirty) page.finish();
            if (request) page.openEntry(request.index, request.workspace, request.revision);
        }
    }
    PresetFile { id: desks; section: "workspaces"; executable: page.executable }

    component EntryButton: ActionButton {
        id: button
        required property var app
        required property string detail
        property bool picker: false
        implicitHeight: 58
        Layout.fillWidth: true
        Accessible.name: text + " · " + detail
        background: HoverFill {
            radius: Tokens.radius
            targetColor: button.hovered || button.visualFocus ? Tokens.hover : "transparent"
        }
        contentItem: RowLayout {
            spacing: 12
            Item {
                implicitWidth: 32
                implicitHeight: 32
                Image {
                    id: logo
                    anchors.fill: parent
                    source: button.app?.icon ? Quickshell.iconPath(button.app.icon, true) : ""
                    fillMode: Image.PreserveAspectFit
                }
                TaskGlyph {
                    anchors.centerIn: parent
                    visible: logo.status !== Image.Ready
                    appId: button.app?.id ?? ""
                    categories: button.app?.categories ?? []
                    ink: Tokens.accent
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                PageText { Layout.fillWidth: true; text: button.text; font.pixelSize: Tokens.body; font.weight: Font.Medium; color: Tokens.text }
                PageText { Layout.fillWidth: true; text: button.detail; font.pixelSize: Tokens.caption }
            }
            Glyph { ink: Tokens.muted; visible: button.enabled; kind: button.picker ? "plus" : "next"; size: 17 }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Field {
            id: search
            visible: !page.dirty || page.picking
            Layout.fillWidth: true
            placeholderText: page.picking ? "Найти приложение" : "Поиск по командам и столам"
            Accessible.name: placeholderText
        }
        ActionButton {
            visible: !page.dirty
            enabled: !startup.busy && !desks.busy
            text: "Обновить"
            onClicked: { startup.refresh(); desks.refresh(); }
        }
        ActionButton {
            visible: !page.dirty
            enabled: !!startup.value && !startup.busy
            leadingGlyph: "plus"
            text: "Добавить"
            selected: true
            onClicked: page.openEntry(-1, "")
        }
        ActionButton {
            visible: page.picking
            text: "Своя команда"
            leadingGlyph: "code"
            onClicked: page.choose(null)
        }
        PageText {
            visible: page.dirty && !page.picking
            Layout.fillWidth: true
            text: page.chosen?.name || (page.indexEditing < 0 ? "Новая команда" : "Редактирование")
            heading: true
        }
        ActionButton {
            visible: page.dirty
            text: "Отмена"
            enabled: !startup.busy
            onClicked: { page.finish(); startup.issue = ""; }
        }
        ActionButton {
            visible: page.dirty && !page.picking
            enabled: !startup.busy && page.valid && Object.keys(page.draft).length > 0
            text: "Сохранить"
            selected: true
            onClicked: startup.save(Object.assign({index:page.indexEditing}, page.draft))
        }
    }
    PageText {
        Layout.fillWidth: true
        text: startup.issue || desks.issue || startup.feedback
        visible: !!text
        color: startup.issue || desks.issue ? Tokens.warning : Tokens.accent
        wrapMode: Text.Wrap
    }

    SettingsGroup {
        visible: !page.dirty
        heading: "При входе"
        icon: "autostart"
        description: "Изменения вступят в силу при следующем запуске Niri."
        PageText {
            visible: !!startup.value && !rows.count
            text: startup.value?.length ? "Нет совпадений" : "Добавьте приложение или команду."
        }
        Repeater {
            id: rows
            model: page.dirty ? [] : (startup.value ?? []).map((row, index) => {
                const app = page.application(row);
                const name = app?.name || page.commandLabel(row);
                return {row, index, app, name};
            }).filter(item => [item.name, item.row.command, item.row.workspace].join(" ").toLowerCase().includes(search.text.trim().toLowerCase()))
            RowLayout {
                id: line
                required property var modelData
                readonly property var row: modelData.row
                Layout.fillWidth: true
                enabled: !startup.busy && !row.readonly
                EntryButton {
                    app: line.modelData.app
                    text: line.modelData.name
                    detail: line.row.readonly ? "Только чтение" : (line.row.workspace || "Автоматически")
                        + "  ·  " + (line.row.network ? "После сети" : "При входе")
                        + (line.row.delay ? " + " + line.row.delay + " с" : "")
                    onClicked: page.openEntry(line.modelData.index, "")
                }
                QuickSwitch {
                    visible: !line.row.readonly
                    text: "Запускать при входе · " + line.modelData.name
                    checkedState: !!line.row.enabled
                    onClicked: startup.save({index:line.modelData.index, enabled:!checkedState})
                }
            }
        }
    }
    SettingsGroup {
        visible: page.picking
        heading: page.values.workspace ? "Добавить на стол «" + page.values.workspace + "»" : "Установленные приложения"
        icon: "autostart"
        PageText { visible: !apps.count; text: "Нет совпадений" }
        ListView {
            id: apps
            Layout.fillWidth: true
            implicitHeight: Math.min(390, count * 58)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: !page.picking ? [] : DesktopEntries.applications.values.filter(a => a.name && !a.noDisplay
                && (a.name + " " + a.id).toLowerCase().includes(search.text.trim().toLowerCase()))
                .sort((a,b) => a.name.localeCompare(b.name))
            delegate: EntryButton {
                required property var modelData
                width: apps.width
                app: modelData
                text: app.name
                detail: app.id
                picker: true
                onClicked: page.choose(app)
            }
        }
    }
    SettingsGroup {
        visible: page.dirty && !page.picking
        heading: "Параметры запуска"
        icon: "autostart"
        enabled: !startup.busy
        SettingToggle {
            text: "Запускать при входе"
            current: page.values.enabled ?? true
            resetValue: page.original.enabled ?? true
            resetHint: "Как в файле"
            onEdited: state => page.change("enabled", state)
        }
        SettingRange {
            title: "Задержка"
            current: page.values.delay ?? 0
            minimum: 0
            maximum: 300
            suffix: " с"
            resetValue: page.original.delay ?? 0
            resetHint: "Как в файле"
            onEdited: value => page.change("delay", value)
        }
        SettingToggle {
            text: "Дождаться сети"
            current: page.values.network ?? false
            resetValue: page.original.network ?? false
            resetHint: "Как в файле"
            onEdited: state => page.change("network", state)
        }
        PageText {
            visible: !!page.values.network
            Layout.fillWidth: true
            text: "Задержка отсчитывается после подключения. Если за 45 секунд сеть не появится, запуск будет пропущен."
            wrapMode: Text.Wrap
        }
        ActionButton {
            visible: page.fromCatalog
            text: page.advanced ? "Скрыть команду" : "Изменить команду"
            leadingGlyph: "code"
            onClicked: page.advanced = !page.advanced
        }
        ColumnLayout {
            visible: !page.fromCatalog || page.advanced
            Layout.fillWidth: true
            spacing: 10
            PresetChoice {
                title: "Запуск"
                choices: [[true,"Через оболочку"],[false,"Напрямую"]]
                current: page.values.shell ?? true
                original: page.original.shell ?? true
                onEdited: value => page.change("shell", value)
            }
            PresetText {
                title: page.values.shell ? "Команда" : "Аргументы JSON"
                current: page.values.command ?? ""
                original: page.original.command ?? ""
                hint: page.values.shell ? "firefox --private-window" : '["kitty", "-e", "fish"]'
                onEdited: value => page.change("command", value)
            }
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.values.shell ? "Введите доверенную команду, как в терминале." : "Укажите программу и её аргументы в массиве JSON."
            }
        }
    }
    SettingsGroup {
        visible: page.dirty && !page.picking
        heading: "Рабочий стол"
        icon: "workspace"
        enabled: !startup.busy
        description: page.spaces.length ? "Размещение при входе в сеанс." : "Добавьте именованные столы в разделе «Рабочие столы»."
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.gap
            Repeater {
                model: [{name:"", output:""}, ...page.spaces]
                ActionButton {
                    required property var modelData
                    width: Math.min(implicitWidth, parent.width)
                    text: !modelData.name ? "Автоматически" : modelData.name + (modelData.output ? " · " + modelData.output : "")
                    selected: (page.values.workspace ?? "") === modelData.name
                    onClicked: page.change("workspace", modelData.name)
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: page.missing && !desks.busy
            text: "Стол «" + page.values.workspace + "» недоступен. Выберите другой."
            color: Tokens.warning
            wrapMode: Text.Wrap
        }
        ActionButton {
            text: "Всегда открывать на одном столе → Правила окон"
            Layout.maximumWidth: parent.width
            onClicked: page.openRules()
        }
    }
    ActionButton {
        visible: page.indexEditing >= 0
        leadingGlyph: "trash"
        text: page.removing ? "Подтвердить удаление" : "Удалить запись"
        enabled: !startup.busy
        onClicked: {
            if (page.removing) startup.save({index:page.indexEditing,delete:true});
            else page.removing = true;
        }
    }
}
