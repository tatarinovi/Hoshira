pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "UmbrielShortcutInfo.js" as Info

ColumnLayout {
    id: page
    required property var source
    required property var link
    property string shortcutTarget: ""
    Layout.fillWidth: true
    spacing: 16
    enabled: available

    readonly property bool available: !!source?.ready && !source.busy
    readonly property string configuredMod: source.get("general.mod_key", "")
    readonly property string modifier: configuredMod || "Super"
    readonly property string executable: link.executable || "hoshira"
    readonly property var catalog: Info.catalog(executable, Quickshell.env("HOME"), Quickshell.shellDir)
    readonly property var applications: {
        const byCommand = new Map();
        for (const app of DesktopEntries.applications.values) {
            if (!app.name || app.noDisplay) continue;
            byCommand.set(Info.application(executable, app.id, false), app);
            byCommand.set(Info.application(executable, app.id, true), app);
        }
        return byCommand;
    }
    readonly property var entries: source.ready ? Info.entries(source, modifier, catalog, applications) : []
    readonly property var matches: {
        const words = search.text.toLowerCase().trim().split(/\s+/);
        return entries.filter(row => Info.matches(row, filter, words, modifier));
    }
    property string filter: ""
    property var editing: null
    property string pending: ""
    property string notice: ""

    function edit(row: var): void {
        notice = "";
        editing = null;
        editing = row;
    }
    function reveal(): void {
        if (!available || !pending) return;
        const key = pending;
        pending = "";
        const row = entries.find(e => e.key === key)
            ?? entries.find(e => e.canonical === Info.canonical(key, modifier));
        filter = "";
        search.clear();
        if (row) edit(row);
        else {
            editing = null;
            search.text = key;
            notice = Tr.t("umbrielShortcuts.shortcut") + key + Tr.t("umbrielShortcuts.more");
        }
    }
    onShortcutTargetChanged: if (shortcutTarget) {
        pending = shortcutTarget;
        Qt.callLater(page.reveal);
    }
    onAvailableChanged: if (available) Qt.callLater(page.reveal)
    Component.onCompleted: {
        pending = shortcutTarget;
        Qt.callLater(page.reveal);
    }

    SettingsGroup {
        visible: !page.editing
        heading: Tr.t("umbrielShortcuts.shortcuts")
        icon: "keyboard"
        description: page.configuredMod ? "Mod — " + page.modifier
            : Tr.t("umbrielShortcuts.modSuperAlt")
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: search
                objectName: "umbrielShortcutSearch"
                Layout.fillWidth: true
                placeholderText: Tr.t("umbrielShortcuts.shortcutActionCommand")
                Accessible.name: Tr.t("common.searchShortcuts")
                onTextEdited: page.notice = ""
                Keys.onReturnPressed: if (page.matches.length) page.edit(page.matches[0])
            }
            ActionButton {
                text: Tr.t("common.add")
                leadingGlyph: "plus"
                selected: true
                onClicked: page.edit({key: "", value: null, inherited: null, local: false, global: false})
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [["",Tr.t("common.all")],["local",Tr.t("umbrielShortcuts.local")],["include",Tr.t("common.include")],["spawn",Tr.t("common.launch")],
                    ["locked",Tr.t("umbrielShortcuts.locked")],["global",Tr.t("common.apps")],["conflict",Tr.t("umbrielShortcuts.conflict")]]
                ActionButton {
                    required property var modelData
                    text: modelData[1]
                    selected: page.filter === modelData[0]
                    onClicked: page.filter = modelData[0]
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !!text
            color: Tokens.warning
            wrapMode: Text.Wrap
            text: page.notice || (page.source.ready && !page.source.get("keybinds", null)
                ? Tr.t("umbrielShortcuts.recordingKeybindsBuiltinShortcutsUmbriel") : "")
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.matches.length ? page.matches.length + Tr.t("common.of") + page.entries.length
                : page.entries.length ? Tr.t("common.noMatches") : Tr.t("umbrielShortcuts.noShortcuts")
        }
        Repeater {
            model: page.matches
            ActionButton {
                id: summary
                required property int index
                required property var modelData
                readonly property var bind: Info.unpack(modelData.value)
                Layout.fillWidth: true
                implicitHeight: Math.max(56, contentItem.implicitHeight + 12)
                text: modelData.name
                Accessible.name: [text, modelData.key || Tr.t("common.disabled"), modelData.origin,
                    modelData.conflict ? Tr.t("common.conflict") : ""].join(" · ")
                onClicked: page.edit(page.matches[index])
                contentItem: RowLayout {
                    spacing: 8
                    Glyph {
                        kind: summary.modelData.icon
                        ink: summary.modelData.conflict ? Tokens.warning : Tokens.muted
                        size: 18
                    }
                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Layout.preferredWidth: 260
                        PageText {
                            Layout.fillWidth: true
                            color: Tokens.text
                            text: summary.text
                        }
                        PageText {
                            Layout.fillWidth: true
                            font.pixelSize: Tokens.caption
                            color: summary.modelData.conflict ? Tokens.warning : Tokens.muted
                            text: [summary.modelData.conflict ? Tr.t("common.conflict") : "", summary.modelData.origin,
                                summary.bind.allow_when_locked ? Tr.t("umbrielShortcuts.locked") : "",
                                summary.bind.cooldown_ms ? summary.bind.cooldown_ms + Tr.t("common.millisecondsSuffix") : "",
                                summary.bind.release && summary.bind.action ? Tr.t("umbrielShortcuts.exists") : ""].filter(Boolean).join(" · ")
                        }
                    }
                    Rectangle {
                        Layout.maximumWidth: Math.max(108, summary.width * 0.43)
                        implicitWidth: cap.implicitWidth + 16
                        implicitHeight: 28
                        radius: Tokens.corner(8)
                        color: Tokens.expressive ? Tokens.surfaceHighest : Qt.alpha(Tokens.text, 0.075)
                        PageText {
                            id: cap
                            anchors.fill: parent
                            anchors.margins: 4
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Tokens.caption
                            text: summary.modelData.key || Tr.t("common.disabled")
                            color: Tokens.text
                        }
                    }
                }
            }
        }
    }
    Loader {
        Layout.fillWidth: true
        active: !!page.editing
        visible: active
        sourceComponent: UmbrielShortcutEditor {
            objectName: "umbrielShortcutEditor"
            source: page.source
            link: page.link
            entry: page.editing
            entries: page.entries
            modifier: page.modifier
            catalog: page.catalog
            onDone: {
                page.editing = null;
                search.forceActiveFocus();
            }
        }
    }
}
