pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
    spacing: 16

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
            return Tr.t("umbrielAutostart.hoshiraExistsListRecording");
        if (others.some(c => c.trim() === value)) return Tr.t("umbrielAutostart.commandExistsList");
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
        heading: Tr.t("common.umbriel")
        icon: "autostart"
        description: page.commands.length > 1 ? Tr.t("umbrielAutostart.commandsWithoutTimeoutLoadingApps") : ""
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: page.shellCount > 1 || page.shellHidden ? Tokens.warning : Tokens.muted
            text: page.shellCount > 1 ? Tr.t("umbrielAutostart.onlySingleLaunchHoshira")
                : page.shellHidden ? Tr.t("umbrielAutostart.localListLaunchHoshiraCheck")
                : page.shellCount ? Tr.t("umbrielAutostart.hoshiraListXdg")
                : Tr.t("umbrielAutostart.hoshira")
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: !page.local && page.inherited.length > 0
            text: Tr.t("umbrielAutostart.commands")
        }
        ColumnLayout {
            visible: !page.opened
            Layout.fillWidth: true
            spacing: 8
            PageText { visible: !page.commands.length; text: Tr.t("umbrielAutostart.commandsNo") }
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
                spacing: 8
                ActionButton {
                    leadingGlyph: "plus"
                    text: Tr.t("common.chooseApp")
                    selected: true
                    onClicked: page.openEntry(-1, true)
                }
                ActionButton { text: Tr.t("common.customCommand"); leadingGlyph: "code"; onClicked: page.openEntry(-1, false) }
                ActionButton {
                    visible: page.local
                    text: page.inherited.length ? Tr.t("umbrielAutostart.restoreInherited") : Tr.t("umbrielAutostart.removeLocalList")
                    onClicked: page.source.reset(page.path)
                }
            }
        }
    }
    SettingsGroup {
        visible: page.opened
        heading: page.editing < 0 ? Tr.t("common.newCommand") : Tr.t("common.editCommand")
        icon: "code"
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: command
                objectName: "umbrielCommand"
                Layout.fillWidth: true
                placeholderText: Tr.t("display.privateWindow")
                Accessible.name: Tr.t("common.command")
                onAccepted: page.accept()
            }
            ActionButton {
                text: page.picking ? Tr.t("umbrielAutostart.hideList") : Tr.t("common.apps")
                onClicked: {
                    page.picking = !page.picking;
                    if (page.picking) search.forceActiveFocus();
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.problem || Tr.t("umbrielAutostart.onlyCommandsBinShApps")
            color: page.problem ? Tokens.warning : Tokens.muted
        }
        Field {
            id: search
            visible: page.picking
            Layout.fillWidth: true
            placeholderText: Tr.t("common.nameIdApps")
            Accessible.name: placeholderText
        }
        PageText { visible: page.picking && !apps.count; text: Tr.t("common.matchesNo") }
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
                ActionButton { text: Tr.t("common.cancel"); onClicked: page.closeEntry() }
            ActionButton {
                text: page.editing < 0 ? Tr.t("common.backToList") : Tr.t("common.done")
                selected: true
                enabled: !!command.text.trim() && !page.problem && page.commands[page.editing] !== command.text
                onClicked: page.accept()
            }
        }
    }
}
