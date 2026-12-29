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

    readonly property string path: "general.autostart"
    readonly property var commands: source.get(path, [])
    readonly property var inherited: source.inherited(path, [])
    readonly property bool local: source.has(path)
    readonly property int shellCount: commands.filter(isHoshira).length
    readonly property bool shellHidden: !shellCount && local && inherited.some(isHoshira)
    property int editing: -2
    property bool picking: false
    readonly property bool opened: editing !== -2
    readonly property string problem: {
        const value = command.text.trim();
        if (!value) return "";
        const others = commands.filter((_, i) => i !== editing);
        if (isHoshira(value) && others.some(isHoshira))
            return "Hoshira уже есть в списке. Измените существующую запись.";
        if (others.some(c => c.trim() === value)) return "Такая команда уже есть в списке.";
        return "";
    }

    // Распознаём известные способы запуска, не пытаясь исполнять или разбирать скрипт.
    function isHoshira(value: string): bool {
        const line = value.replace(/['"]/g, "").trim();
        return /(^|[\s/;&|])dev\s+umbriel(\s|$|[;&|])/i.test(line)
            || /(^|[\s/;&|])hoshira(?:$|[;&|]|\s+(?:start|run|core|ui|umbriel)(?:\s|$|[;&|]))/i.test(line)
            || /(^|[\s/;&|])(?:start-hoshira|hoshira-(?:umbriel|session|shell|start|core|ui))\b/i.test(line)
            || /hoshira\/quickshell\b|quickshell\s+.*hoshira\b|gtk-launch\s+(?:[\w.-]+\.)?hoshira(?:-shell)?\.desktop\b/i.test(line);
    }
    function openEntry(index: int, catalog: bool): void {
        editing = index;
        command.text = commands[index] ?? "";
        search.clear();
        picking = catalog;
        (catalog ? search : command).forceActiveFocus();
    }
    function accept(): void {
        if (!opened || !enabled || !command.text.trim() || problem) return;
        const next = commands.slice();
        next[editing < 0 ? next.length : editing] = command.text;
        editing = -2;
        source.set(path, next);
    }
    function closeEntry(): void {
        editing = -2;
        picking = false;
    }
    onCommandsChanged: closeEntry()
    onEnabledChanged: if (!enabled) closeEntry()

    SettingsGroup {
        heading: "При входе в Umbriel"
        icon: "autostart"
        description: "Команды выполнятся при следующем запуске Umbriel. Порядок задаёт очередь запуска, готовности предыдущего приложения Umbriel не ждёт."
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: page.shellCount > 1 || page.shellHidden ? Tokens.warning : Tokens.accent
            text: page.shellCount > 1 ? "Найдено несколько запусков Hoshira. Оставьте один способ запуска оболочки."
                : page.shellHidden ? "Локальный список заменяет запуск Hoshira из подключённого файла. Проверьте, как оболочка запустится при следующем входе."
                : page.shellCount ? "Hoshira уже в списке. Не дублируйте запуск через XDG или службу сеанса."
                : "Если Hoshira запускает служба сеанса, XDG или ваш скрипт, повторно добавлять её не нужно."
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: !page.local && page.inherited.length > 0
            text: "Команды из подключённого файла. Первое изменение создаст локальную копию всего списка."
        }
        ColumnLayout {
            visible: !page.opened
            Layout.fillWidth: true
            spacing: 10
            PageText { visible: !page.commands.length; text: "В списке Umbriel пока нет команд." }
            Repeater {
                model: page.commands
                UmbrielStartupRow {
                    entries: page.commands
                    readonly property bool shell: page.isHoshira(modelData)
                    title: shell ? "Hoshira" : modelData
                    detail: shell ? modelData : ""
                    onEdit: page.openEntry(index, false)
                    onChanged: values => page.source.set(page.path, values)
                }
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    leadingGlyph: "plus"
                    text: "Выбрать приложение"
                    selected: true
                    onClicked: page.openEntry(-1, true)
                }
                ActionButton { text: "Своя команда"; leadingGlyph: "code"; onClicked: page.openEntry(-1, false) }
                ActionButton {
                    visible: page.local
                    text: page.inherited.length ? "Вернуть из подключённого файла" : "Убрать локальный список"
                    onClicked: page.source.reset(page.path)
                }
            }
        }
    }
    SettingsGroup {
        visible: page.opened
        heading: page.editing < 0 ? "Новая команда" : "Изменить команду"
        icon: "code"
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: command
                objectName: "umbrielCommand"
                Layout.fillWidth: true
                placeholderText: "firefox --private-window"
                Accessible.name: "Команда"
                onAccepted: page.accept()
            }
            ActionButton {
                text: page.picking ? "Скрыть список" : "Приложения"
                onClicked: {
                    page.picking = !page.picking;
                    if (page.picking) search.forceActiveFocus();
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.problem || "Указывайте только доверенные команды для /bin/sh. Приложения из каталога открывает gtk-launch."
            color: page.problem ? Tokens.warning : Tokens.muted
        }
        Field {
            id: search
            visible: page.picking
            Layout.fillWidth: true
            placeholderText: "Название или ID приложения"
            Accessible.name: placeholderText
        }
        PageText { visible: page.picking && !apps.count; text: "Совпадений нет" }
        ListView {
            id: apps
            visible: page.picking
            Layout.fillWidth: true
            implicitHeight: Math.min(5, count) * 52
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            // В команду не попадают Exec, название или метасимволы оболочки.
            model: !page.picking ? [] : DesktopEntries.applications.values.filter(app =>
                app.name && !app.noDisplay && /^[A-Za-z0-9_][A-Za-z0-9_.+-]*$/.test(app.id)
                && (app.name + " " + app.id).toLowerCase().includes(search.text.trim().toLowerCase()))
                .sort((a, b) => a.name.localeCompare(b.name))
            delegate: ActionButton {
                id: entry
                required property var modelData
                width: apps.width
                height: 52
                text: modelData.name
                Accessible.name: text + " · " + modelData.id
                onClicked: {
                    command.text = "gtk-launch " + modelData.id + ".desktop";
                    page.picking = false;
                    command.forceActiveFocus();
                }
                contentItem: RowLayout {
                    Image {
                        source: entry.modelData.icon ? Quickshell.iconPath(entry.modelData.icon, true) : ""
                        visible: status === Image.Ready
                        sourceSize: Qt.size(26, 26)
                    }
                    ColumnLayout {
                        spacing: 2
                        PageText { Layout.fillWidth: true; text: entry.text; color: Tokens.text }
                        PageText { Layout.fillWidth: true; text: entry.modelData.id; font.pixelSize: Tokens.caption }
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
                ActionButton { text: "Отмена"; onClicked: page.closeEntry() }
            ActionButton {
                text: page.editing < 0 ? "В список" : "Готово"
                selected: true
                enabled: !!command.text.trim() && !page.problem && page.commands[page.editing] !== command.text
                onClicked: page.accept()
            }
        }
    }
}
