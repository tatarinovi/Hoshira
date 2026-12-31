pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "RuleInfo.js" as Info
import "UmbrielRuleFields.js" as Rules

ColumnLayout {
    id: page
    required property var source
    required property var link
    property string ruleTarget: ""
    Layout.fillWidth: true
    spacing: 16
    enabled: available

    readonly property bool available: !!source?.ready && !source.busy
    readonly property var localRules: source?.ready ? source.local("window_rule", []) : []
    readonly property var included: source?.ready ? source.inherited("window_rule", []) : []
    readonly property bool cleared: !!source?.ready && source.has("window_rule") && !localRules.length
    readonly property var windows: (link?.desktop?.windows ?? []).filter(w => w.app_id || w.title)
    property int editing: -1
    property bool creating: false
    property string app: ""
    property string caption: ""
    property int templateIndex: 0
    property int section: 0
    property bool removing: false
    property string pending: ""
    readonly property var rule: localRules[editing] ?? ({})
    readonly property bool listing: !creating && editing < 0

    onRuleTargetChanged: {
        if (ruleTarget) pending = ruleTarget;
        Qt.callLater(openTarget);
    }
    onAvailableChanged: if (available) Qt.callLater(openTarget)
    onLocalRulesChanged: if (editing >= localRules.length) edit(-1)

    function openTarget(): void {
        if (!available || !pending) return;
        const id = pending;
        pending = "";
        const index = localRules.findIndex(r => Object.keys(r.match ?? {}).length === 1
            && Rules.array(r.match?.app_id).length === 1 && Rules.array(r.match?.app_id)[0] === Info.exact(id));
        if (index >= 0) edit(index);
        else start(id);
    }
    function edit(index: int): void {
        removing = creating = false;
        section = 0;
        editing = index;
    }
    function start(id: string): void {
        edit(-1);
        app = id;
        caption = "";
        templateIndex = 0;
        creating = true;
    }
    function append(match: var, properties: var): void {
        const row = Object.assign({}, properties);
        if (Object.keys(match).length) row.match = match;
        const index = localRules.length;
        source.set("window_rule", localRules.concat([row]));
        edit(index);
        section = 1;
    }
    function update(next: var): void {
        if (!available || editing < 0 || editing >= localRules.length) return;
        const rows = localRules.slice();
        rows[editing] = next;
        removing = false;
        source.set("window_rule", rows);
    }
    function move(offset: int): void {
        const rows = localRules.slice();
        const next = editing + offset;
        rows.splice(next, 0, rows.splice(editing, 1)[0]);
        editing = next;
        removing = false;
        source.set("window_rule", rows);
    }
    function remove(): void {
        const rows = localRules.slice();
        rows.splice(editing, 1);
        edit(-1);
        // Явный [] отключил бы и все правила из include.
        if (rows.length) source.set("window_rule", rows);
        else source.reset("window_rule");
    }

    SettingsGroup {
        visible: page.listing
        heading: Tr.t("common.orderRules")
        icon: "rules"
        description: Tr.t("umbrielWindowRules.firstRulesMatches")
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: search
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                placeholderText: Tr.t("common.findRule")
                Accessible.name: placeholderText
            }
            ActionButton {
                text: Tr.t("common.addRule")
                leadingGlyph: "plus"
                selected: true
                onClicked: page.start("")
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: page.cleared
            wrapMode: Text.Wrap
            color: Tokens.warning
            text: Tr.t("umbrielWindowRules.listRules")
        }
        ActionButton {
            visible: page.cleared
            text: Tr.t("umbrielWindowRules.restoreInherited")
            onClicked: page.source.reset("window_rule")
        }
        RuleList { rows: page.included; inherited: true }
        RuleList { rows: page.localRules; inherited: false }
        PageText {
            visible: !page.localRules.length
            text: Tr.t("umbrielWindowRules.noRules")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
    }

    component RuleList: ColumnLayout {
        id: list
        required property var rows
        required property bool inherited
        readonly property var entries: rows.map((row,i) => ({
            index:i, title:Rules.summary(row,true) || Tr.t("common.allWindows"), detail:Rules.summary(row,false) || Tr.t("umbrielWindowRules.withoutActions")
        })).filter(r => (r.title+" "+r.detail+" "+JSON.stringify(rows[r.index])).toLowerCase().includes(search.text.trim().toLowerCase()))
        Layout.fillWidth: true
        visible: rows.length > 0
        spacing: 6
        PageText {
            Layout.fillWidth: true
            text: (list.inherited ? (page.cleared ? Tr.t("umbrielWindowRules.disabled") : Tr.t("common.include")) : Tr.t("umbrielWindowRules.primaryFile")) + "  ·  " + list.rows.length
            color: Tokens.accent
            wrapMode: Text.Wrap
        }
        PageText { visible: !list.entries.length; text: Tr.t("common.noMatches") }
        Repeater {
            model: page.listing ? list.entries : []
            ActionButton {
                id: entry
                required property var modelData
                property bool expanded: false
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: Math.max(60, contentItem.implicitHeight + 18)
                leadingGlyph: list.inherited ? "lock" : "window"
                text: modelData.title
                Accessible.description: modelData.detail
                onClicked: {
                    if (list.inherited) expanded = !expanded;
                    else page.edit(modelData.index);
                }
                contentItem: ColumnLayout {
                    spacing: 4
                    PageText {
                        Layout.fillWidth: true
                        text: (entry.modelData.index + 1) + "  ·  " + entry.text
                        wrapMode: entry.expanded ? Text.WrapAnywhere : Text.NoWrap
                        color: Tokens.text
                        font.weight: Font.DemiBold
                    }
                    PageText {
                        Layout.fillWidth: true
                        text: entry.modelData.detail
                        wrapMode: entry.expanded ? Text.Wrap : Text.NoWrap
                        font.pixelSize: Tokens.caption
                    }
                    ActionButton {
                        visible: entry.expanded && !page.cleared
                        text: Tr.t("umbrielWindowRules.extendMainFile")
                        leadingGlyph: "plus"
                        onClicked: page.append(list.rows[entry.modelData.index].match ?? {}, {})
                    }
                }
            }
        }
    }

    RowLayout {
        visible: !page.listing
        Layout.fillWidth: true
        ActionButton {
            leadingGlyph: "back"
            Accessible.name: Tr.t("umbrielWindowRules.backToRules")
            onClicked: page.edit(-1)
        }
        PageText {
            heading: true
            Layout.fillWidth: true
            text: page.creating ? Tr.t("common.newRule") : Tr.t("umbrielWindowRules.rule") + (page.editing + 1)
        }
        ActionButton {
            visible: !page.creating
            leadingGlyph: "up"
            Accessible.name: Tr.t("common.moveUp")
            enabled: page.editing > 0
            onClicked: page.move(-1)
        }
        ActionButton {
            visible: !page.creating
            leadingGlyph: "down"
            Accessible.name: Tr.t("common.moveDown")
            enabled: page.editing + 1 < page.localRules.length
            onClicked: page.move(1)
        }
        ActionButton {
            visible: !page.creating
            leadingGlyph: "trash"
            Accessible.name: Tr.t("common.deleteRule")
            text: page.removing ? Tr.t("common.deleteQuestion") : ""
            onClicked: {
                if (page.removing) page.remove();
                else page.removing = true;
            }
        }
    }
    PageText {
        Layout.fillWidth: true
        visible: !page.listing && !page.creating
        readonly property string title: Rules.summary(page.rule,true)
        text: title || Tr.t("umbrielWindowRules.withoutRuleWindows")
        color: title ? Tokens.accent : Tokens.warning
        wrapMode: Text.Wrap
    }
    Loader {
        active: page.creating || (page.editing >= 0 && page.section === 0)
        visible: active
        Layout.fillWidth: true
        sourceComponent: SettingsGroup {
            id: picker
            property bool picking: false
            heading: Tr.t("umbrielWindowRules.selectionWindows")
            icon: "shot_select"
            description: page.creating ? Tr.t("umbrielWindowRules.enterIdAppsTitleWindows")
                : Tr.t("umbrielWindowRules.selectionIdTitleFields")
            ActionButton {
                text: picker.picking ? Tr.t("umbrielWindowRules.closeList") : Tr.t("umbrielWindowRules.windows") + page.windows.length
                onClicked: picker.picking = !picker.picking
            }
            PageText { visible: picker.picking && !page.windows.length; text: Tr.t("umbrielWindowRules.windowsNo") }
            Repeater {
                model: picker.picking ? page.windows : []
                RowLayout {
                    id: win
                    required property var modelData
                    Layout.fillWidth: true
                    function choose(withTitle: bool): void {
                        const app = modelData.app_id ?? "";
                        const title = withTitle ? modelData.title : "";
                        if (page.creating) {
                            page.app = app;
                            page.caption = title;
                        } else {
                            const row = Rules.change(page.rule,"match.app_id",Info.exact(app) || null);
                            page.update(Rules.change(row,"match.title",Info.exact(title) || null));
                        }
                        picker.picking = false;
                    }
                    ActionButton {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: [win.modelData.app_id,win.modelData.title].filter(Boolean).join(" · ")
                        Accessible.description: win.modelData.app_id ? Tr.t("common.chooseApp") : Tr.t("umbrielWindowRules.chooseTitle")
                        onClicked: win.choose(!win.modelData.app_id)
                    }
                    ActionButton {
                        visible: !!win.modelData.app_id && !!win.modelData.title
                        text: Tr.t("umbrielWindowRules.withTitle")
                        onClicked: win.choose(true)
                    }
                }
            }
            PresetText {
                visible: page.creating
                title: Tr.t("common.idApps")
                current: page.app
                original: ""
                hint: Tr.t("umbrielWindowRules.exampleOrgGnomeTexteditor")
                onEdited: value => page.app = value
            }
            PresetText {
                visible: page.creating
                title: Tr.t("common.title")
                current: page.caption
                original: ""
                hint: Tr.t("umbrielWindowRules.any")
                onEdited: value => page.caption = value
            }
        }
    }
    SettingsGroup {
        visible: page.creating
        heading: Tr.t("common.templates")
        icon: "modules"
        readonly property bool global: !page.app && !page.caption
        id: setup
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Rules.templates
                ActionButton {
                    required property var modelData
                    required property int index
                    text: modelData[0]
                    selected: page.templateIndex === index
                    onClicked: page.templateIndex = index
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Rules.summary(Rules.templates[page.templateIndex][1],false) || Tr.t("umbrielWindowRules.manual")
        }
        PageText {
            visible: page.cleared
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Tokens.warning
            text: Tr.t("umbrielWindowRules.rulesAgainRules")
        }
        ActionButton {
            text: setup.global ? Tr.t("umbrielWindowRules.addWindows") : Tr.t("umbrielWindowRules.addList")
            selected: true
            onClicked: {
                const match = {};
                if (page.app) match.app_id = Info.exact(page.app);
                if (page.caption) match.title = Info.exact(page.caption);
                page.append(match,Rules.templates[page.templateIndex][1]);
            }
        }
    }
    Flow {
        visible: page.editing >= 0
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: Rules.sections
            ActionButton {
                required property int index
                required property var modelData
                text: modelData[0]
                selected: index === page.section
                onClicked: page.section = index
            }
        }
    }
    Loader {
        Layout.fillWidth: true
        active: page.editing >= 0
        visible: active
        sourceComponent: UmbrielRuleEditor {
            rule: page.rule
            section: page.section
            onEdited: next => page.update(next)
        }
    }
}
