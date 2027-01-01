pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../design"
import "../services"
import "../services/ShortcutInfo.js" as Info

RowLayout {
    id: page
    objectName: "shortcutPage"
    required property string executable
    signal openRule(string appId)
    property string editing: ""
    readonly property bool hasChanges: !!editor.item && (editor.item as ShortcutEditor).hasChanges
    property string pendingKey: ""
    property bool singleBinding: false
    property var initial: ({})
    property string templateAction: ""
    property int mode: 0
    readonly property var matches: singleBinding && editing ? entries.filter(entry => entry.key === editing)
        : Info.matches(entries, search.text, source.modifier)
    readonly property var entries: (source.value ?? []).map(row => {
        const app = Info.app(row.action);
        const desktop = app && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(app.id) : null;
        return Object.assign({},row,{label:desktop ? Tr.t("common.openPrefix") + desktop.name : Info.title(row.action),
            group:Info.group(row.action),icon:desktop?.icon ?? ""});
    })
    readonly property var groups: ["Hoshira",Tr.t("common.programs"),Tr.t("common.windows"),Tr.t("common.workspaces"),Tr.t("common.monitors"),Tr.t("common.soundMusic"),Tr.t("common.system"),Tr.t("common.commands")]
    readonly property var glyphs: ["modules","autostart","window","workspace","monitor","sound","settings","command"]
    readonly property var sorted: groups.reduce((all,name) => all.concat(matches.filter(row => row.group === name)),[])
    readonly property var actions: Info.catalog(entries, executable, Quickshell.shellDir, desks.value ?? [])
    spacing: 16

    function edit(key: string, type = 0, template = ""): void {
        const item = entries.find(e => e.key === key);
        if (item?.readonly || item?.action.startsWith("release ")) {
            source.feedback = item?.readonly ? Tr.t("shortcuts.shortcutWindowsAltTab") : Tr.t("shortcuts.altSettingsInput");
            return;
        }
        initial = item ?? {};
        mode = type;
        templateAction = template;
        editing = key;
        if (!key) singleBinding = false;
        source.issue = "";
        source.feedback = "";
    }
    function requestEdit(key: string): void {
        pendingKey = key;
        if (!source.busy) source.refresh();
    }
    PresetFile { id: windowRules; executable: page.executable; section: "rules" }
    PresetFile { id: desks; executable: page.executable; section: "workspaces" }
    PresetFile {
        id: source
        executable: page.executable
        section: "shortcuts"
        onAccepted: {
            page.singleBinding = false;
            page.editing = "";
            const key = page.pendingKey;
            if (!key) return;
            page.pendingKey = "";
            if (!value.some(entry => entry.key === key)) {
                source.issue = Tr.t("shortcuts.shortcutSelect");
                return;
            }
            search.clear();
            page.edit(key);
            page.singleBinding = !!page.editing;
            if (!page.editing) search.text = key;
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: 480
        Layout.alignment: Qt.AlignTop
        visible: page.width >= 750 || !page.editing
        spacing: 16
        RowLayout {
            spacing: 8
            Field {
                id: search
                Layout.fillWidth: true
                placeholderText: Tr.t("shortcuts.actionShortcut")
                Accessible.name: Tr.t("common.searchShortcuts")
                enabled: !page.editing
            }
            ActionButton {
                leadingGlyph: "reset"
                Accessible.name: Tr.t("common.refresh")
                enabled: !source.busy && !page.editing
                onClicked: { source.refresh(); desks.refresh(); windowRules.refresh(); }
            }
            ActionButton {
                text: Tr.t("common.add")
                leadingGlyph: "plus"
                selected: true
                enabled: !source.busy && !!source.value && !page.editing
                onClicked: page.edit("new")
            }
        }
        SettingsGroup {
            heading: Tr.t("common.templates")
            icon: "keyboard"
            visible: !search.text && !page.singleBinding
            RowLayout {
                Layout.fillWidth: true
                enabled: !page.editing && !!source.value && !source.busy
                Repeater {
                    model: [[Tr.t("common.program"),"modules",1,""],[Tr.t("common.desktop"),"workspace",0,"focus-workspace 1"],[Tr.t("shortcuts.screenshot"),"capture",0,page.actions.find(a => a.name === Tr.t("common.screenshotAreaScreen"))?.action ?? ""]]
                    ActionButton {
                        id: quick
                        opacity: enabled ? 1 : 0.8
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredWidth: 100
                        implicitHeight: 64
                        text: modelData[0]
                        contentItem: ColumnLayout {
                            Glyph { Layout.alignment: Qt.AlignHCenter; kind: quick.modelData[1]; ink: Tokens.muted }
                            PageText { Layout.alignment: Qt.AlignHCenter; text: quick.text; color: Tokens.text }
                        }
                        onClicked: page.edit("new",modelData[2],modelData[3])
                    }
                }
            }
        }
        PageText {
            visible: !!text
            text: page.editing ? "" : source.issue || source.feedback || (source.value && !page.matches.length ? Tr.t("common.matchesNo") : "")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: source.issue ? Tokens.warning : Tokens.accent
        }
        ListView {
            id: list
            spacing: 4
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Math.max(300,(page.Window.window?.height ?? 820) - (search.text ? 170 : 314)))
            model: page.sorted
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            section.property: "group"
            section.delegate: PageText {
                required property string section
                text: section
                height: 40
                heading: true
            }
            delegate: ActionButton {
                id: summary
                opacity: enabled ? 1 : 0.85
                required property var modelData
                width: list.width - 8
                height: 44
                selected: page.editing === modelData.key
                enabled: !source.busy && (!page.editing || selected)
                Accessible.name: modelData.label + " · " + modelData.key
                onClicked: if (!page.editing) page.edit(modelData.key)
                background: HoverFill {
                    radius: Tokens.radius
                    targetColor: summary.selected ? Tokens.panelSelection : summary.hovered || summary.visualFocus ? Tokens.hover : Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.text,0.038)
                }
                contentItem: RowLayout {
                    spacing: 8
                    Image {
                        source: summary.modelData.icon ? Quickshell.iconPath(summary.modelData.icon,true) : ""
                        visible: status === Image.Ready
                        sourceSize: Qt.size(20,20)
                        id: logo
                    }
                    Glyph {
                        size: 18
                        visible: !logo.visible
                        kind: Info.symbol(summary.modelData.action) || page.glyphs[page.groups.indexOf(summary.modelData.group)] || "command"
                        ink: Tokens.muted
                    }
                    PageText { Layout.fillWidth: true; color: Tokens.text; text: summary.modelData.label }
                    Glyph { visible: !!summary.modelData.readonly || summary.modelData.action.startsWith("release "); kind:"lock"; size:14; ink:Tokens.muted }
                    Repeater {
                        model: Info.keyLabels(summary.modelData.key,source.modifier)
                        Rectangle {
                            id: cap
                            required property string modelData
                            implicitWidth: Math.max(28,label.implicitWidth+16)
                            implicitHeight: 28
                            radius: Tokens.corner(8)
                            color: Tokens.expressive ? Tokens.surfaceHighest : Qt.alpha(Tokens.text,0.075)
                            PageText { id: label; anchors.centerIn: parent; text: cap.modelData; color: Tokens.text; font.pixelSize: Tokens.caption }
                        }
                    }
                }
            }
        }
    }
    Loader {
        id: editor
        Layout.fillWidth: true
        Layout.preferredWidth: 394
        Layout.alignment: Qt.AlignTop
        active: !!page.editing
        visible: active
        sourceComponent: ShortcutEditor {
            objectName: "shortcutEditor"
            file: source
            actions: page.actions
            rules: windowRules
            onOpenRule: appId => page.openRule(appId)
            entry: page.initial
            initialMode: page.mode
            preset: page.templateAction
            onCancel: page.edit("")
        }
    }
}
