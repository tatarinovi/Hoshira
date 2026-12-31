pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../modules"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    signal openRule(string appId)
    property int indexEditing: -2
    property bool picking: false
    property bool removing: false
    property bool advanced: false
    property var draft: ({})
    readonly property bool dirty: indexEditing !== -2
    readonly property var original: indexEditing < 0
        ? ({command:"", shell:true, enabled:true, network:false, delay:0, workspace:"", app_id:""})
        : (startup.value?.[indexEditing] ?? {})
    readonly property var values: Object.assign({}, original, draft)
    readonly property bool hasChanges: dirty && Object.keys(draft).length > 0
    readonly property string ruleId: desktopId(values) || values.app_id || commandId(values)
    readonly property var chosen: application(values)
    readonly property bool fromCatalog: !!chosen && !!desktopId(values)
    readonly property bool valid: !!values.command?.trim()
    spacing: 16

    function desktopId(row: var): string {
        if (row.shell || !row.command) return "";
        try {
            const args = JSON.parse(row.command);
            if (args[0] === "gtk-launch" && typeof args[1] === "string")
                return args[1].replace(/\.desktop$/, "");
        } catch (_) {}
        return "";
    }
    function commandId(row: var): string {
        if (!row.command || row.readonly) return "";
        // Only offer a direct command when its executable matches a desktop ID.
        let executable = row.command;
        if (!row.shell) {
            try { executable = JSON.parse(row.command)[0]; } catch (_) { return ""; }
        }
        if (typeof executable !== "string" || !/^[a-zA-Z0-9_./-]+$/.test(executable)) return "";
        const id = executable.split("/").pop();
        return DesktopEntries.applications.values.some(a => a.id === id) ? id : "";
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
    function openEntry(index: int): void {
        if (!startup.value || startup.busy || (index >= 0 && (!startup.value[index] || startup.value[index].readonly))) return;
        finish();
        startup.issue = "";
        startup.feedback = "";
        indexEditing = index;
        if (index < 0) {
            picking = true;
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
        onAccepted: if (page.dirty) page.finish()
    }
    PresetFile { id: windowRules; section: "rules"; executable: page.executable }

    component EntryButton: ActionButton {
        id: button
        required property var app
        required property string detail
        property bool picker: false
        implicitHeight: 56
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
                    ink: Tokens.muted
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                PageText { Layout.fillWidth: true; text: button.text; font.pixelSize: Tokens.body; font.weight: Font.Medium; color: Tokens.text }
                PageText { Layout.fillWidth: true; text: button.detail; font.pixelSize: Tokens.caption }
            }
            Glyph { ink: Tokens.muted; visible: button.enabled; kind: button.picker ? "plus" : "next"; size: 18 }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Field {
            id: search
            visible: !page.dirty || page.picking
            Layout.fillWidth: true
            placeholderText: page.picking ? Tr.t("common.findApp") : Tr.t("autostart.search")
            Accessible.name: placeholderText
        }
        ActionButton {
            visible: !page.dirty
            enabled: !startup.busy && !windowRules.busy
            text: Tr.t("common.refresh")
            onClicked: { startup.refresh(); windowRules.refresh(); }
        }
        ActionButton {
            visible: !page.dirty
            enabled: !!startup.value && !startup.busy
            leadingGlyph: "plus"
            text: Tr.t("common.add")
            selected: true
            onClicked: page.openEntry(-1)
        }
        ActionButton {
            visible: page.picking
            text: Tr.t("common.customCommand")
            leadingGlyph: "code"
            onClicked: page.choose(null)
        }
        PageText {
            visible: page.dirty && !page.picking
            Layout.fillWidth: true
            text: page.chosen?.name || (page.indexEditing < 0 ? Tr.t("common.newCommand") : Tr.t("common.editing"))
            heading: true
        }
        ActionButton {
            visible: page.dirty
            text: Tr.t("common.cancel")
            enabled: !startup.busy
            onClicked: { page.finish(); startup.issue = ""; }
        }
        ActionButton {
            visible: page.dirty && !page.picking
            enabled: !startup.busy && page.valid && Object.keys(page.draft).length > 0
            text: Tr.t("common.save")
            selected: true
            onClicked: startup.save(Object.assign({index:page.indexEditing}, page.draft))
        }
    }
    PageText {
        Layout.fillWidth: true
        text: startup.issue || startup.feedback
        visible: !!text
        color: startup.issue ? Tokens.warning : Tokens.accent
        wrapMode: Text.Wrap
    }

    SettingsGroup {
        visible: !page.dirty
        heading: Tr.t("common.onLogin")
        icon: "autostart"
        description: Tr.t("autostart.changesNextLogin")
        PageText {
            visible: !!startup.value && !rows.count
            text: startup.value?.length ? Tr.t("common.noMatches") : Tr.t("autostart.appCommand")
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
                    detail: line.row.readonly ? Tr.t("common.only") : (line.row.network ? Tr.t("autostart.afterNetwork") : Tr.t("common.onLogin"))
                        + (line.row.delay ? " + " + line.row.delay + Tr.t("common.seconds") : "")
                        + (line.row.workspace ? Tr.t("autostart.binding") + line.row.workspace : "")
                    onClicked: page.openEntry(line.modelData.index)
                }
                QuickSwitch {
                    visible: !line.row.readonly
                    text: Tr.t("autostart.startAtLoginPrefix") + line.modelData.name
                    checkedState: !!line.row.enabled
                    onClicked: startup.save({index:line.modelData.index, enabled:!checkedState})
                }
            }
        }
    }
    SettingsGroup {
        visible: page.picking
        heading: Tr.t("autostart.apps")
        icon: "autostart"
        PageText { visible: !apps.count; text: Tr.t("common.noMatches") }
        ListView {
            id: apps
            Layout.fillWidth: true
            implicitHeight: Math.min(390, count * 56)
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
        heading: Tr.t("autostart.parametersLaunch")
        icon: "autostart"
        enabled: !startup.busy
        SettingToggle {
            text: Tr.t("common.startAtLogin")
            current: page.values.enabled ?? true
            resetValue: page.original.enabled ?? true
            resetHint: Tr.t("common.asInFile")
            onEdited: state => page.change("enabled", state)
        }
        SettingRange {
            title: Tr.t("common.delay")
            current: page.values.delay ?? 0
            minimum: 0
            maximum: 300
            suffix: Tr.t("common.seconds")
            resetValue: page.original.delay ?? 0
            resetHint: Tr.t("common.asInFile")
            onEdited: value => page.change("delay", value)
        }
        SettingToggle {
            text: Tr.t("autostart.waitForNetwork")
            current: page.values.network ?? false
            resetValue: page.original.network ?? false
            resetHint: Tr.t("common.asInFile")
            onEdited: state => page.change("network", state)
        }
        PageText {
            visible: !!page.values.network
            Layout.fillWidth: true
            text: Tr.t("autostart.delayWithoutNetwork45Launch")
            wrapMode: Text.Wrap
        }
        ActionButton {
            visible: page.fromCatalog
            text: page.advanced ? Tr.t("autostart.hideCommand") : Tr.t("common.editCommand")
            leadingGlyph: "code"
            onClicked: page.advanced = !page.advanced
        }
        ColumnLayout {
            visible: !page.fromCatalog || page.advanced
            Layout.fillWidth: true
            spacing: 8
            PresetChoice {
                title: Tr.t("common.launch")
                choices: [[true,Tr.t("autostart.useShell")],[false,Tr.t("autostart.direct")]]
                current: page.values.shell ?? true
                original: page.original.shell ?? true
                onEdited: value => page.change("shell", value)
            }
            PresetText {
                title: page.values.shell ? Tr.t("common.command") : Tr.t("autostart.json")
                current: page.values.command ?? ""
                original: page.original.command ?? ""
                hint: page.values.shell ? "firefox --private-window" : '["kitty", "-e", "fish"]'
                onEdited: value => page.change("command", value)
            }
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.values.shell ? Tr.t("autostart.onlyCommands") : Tr.t("autostart.programJson")
            }
        }
    }
    SettingsGroup {
        visible: page.dirty && !page.picking && (!!page.ruleId || !!page.original.workspace)
        heading: Tr.t("autostart.windows")
        icon: "workspace"
        enabled: !startup.busy
        RulePlacement {
            rules: windowRules
            appId: page.ruleId
            previous: page.original.workspace ?? ""
            legacy: page.values.workspace ?? ""
            onOpenRule: appId => page.openRule(appId)
            onClearLegacy: page.change("workspace","")
        }
    }
    ActionButton {
        visible: page.indexEditing >= 0
        leadingGlyph: "trash"
        text: page.removing ? Tr.t("common.confirmDelete") : Tr.t("common.deleteRecording")
        enabled: !startup.busy
        onClicked: {
            if (page.removing) startup.save({index:page.indexEditing,delete:true});
            else page.removing = true;
        }
    }
}
