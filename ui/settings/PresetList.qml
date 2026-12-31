pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    required property string section
    required property string description
    required property string emptyText
    required property var defaults
    required property Component form
    required property var labelFor
    required property var detailFor
    property int indexEditing: -2
    readonly property bool dirty: indexEditing !== -2
    readonly property var original: indexEditing < 0 ? defaults : (presetSource.value?.[indexEditing] ?? defaults)
    property var draft: ({})
    readonly property var values: Object.assign({},original,draft)
    property bool removing: false
    property bool valid: true
    spacing: 10
    function edit(index: int): void {
        draft = {};
        indexEditing = index;
        removing = false;
        presetSource.issue = "";
        if (index !== -2) presetSource.feedback = "";
    }
    function setValue(field: string, value: var): void {
        const patch = Object.assign({}, draft);
        if (value === original[field]) delete patch[field];
        else patch[field] = value;
        draft = patch;
        removing = false;
    }
    PresetFile {
        id: presetSource
        section: page.section
        executable: page.executable
        onAccepted: page.edit(-2)
    }
    SettingsGroup {
        heading: page.dirty ? (page.indexEditing < 0 ? Tr.t("common.newRecording") : Tr.t("common.editing")) : ({"rules":Tr.t("common.windowRules"),"autostart":Tr.t("presetList.launch"),"workspaces":Tr.t("presetList.namedDesktops")})[page.section]
        icon: page.section === "workspaces" ? "workspace" : page.section
        RowLayout {
            Layout.fillWidth: true
            PageText {
                Layout.fillWidth: true
                text: presetSource.feedback || (page.dirty ? (page.indexEditing === -1 ? Tr.t("common.newRecording") : Tr.t("common.editing")) : presetSource.fileName)
                color: presetSource.feedback ? Tokens.accent : Tokens.muted
            }
            ActionButton { visible: !page.dirty; text: Tr.t("common.refresh"); enabled: !presetSource.busy; onClicked: presetSource.refresh() }
            ActionButton { visible: !page.dirty; text: Tr.t("common.add"); leadingGlyph: "plus"; selected: true; enabled: !presetSource.busy && !!presetSource.value; onClicked: page.edit(-1) }
            ActionButton { visible: page.dirty; text: Tr.t("common.cancel"); enabled: !presetSource.busy; onClicked: page.edit(-2) }
            ActionButton {
                visible: page.dirty
                text: Tr.t("common.save")
                selected: true
                enabled: !presetSource.busy && page.valid && Object.keys(page.draft).length > 0
                onClicked: presetSource.save(Object.assign({index:page.indexEditing},page.draft))
            }
        }
        PageText {
            Layout.fillWidth: true
            text: presetSource.issue || page.description
            color: presetSource.issue ? Tokens.warning : Tokens.muted
            wrapMode: Text.Wrap
        }
        Loader {
            Layout.fillWidth: true
            visible: active
            active: page.dirty
            enabled: !presetSource.busy
            sourceComponent: page.form
        }
        ActionButton {
            visible: page.indexEditing >= 0
            leadingGlyph: "trash"
            text: page.removing ? Tr.t("common.confirmDelete") : Tr.t("common.deleteRecording")
            enabled: !presetSource.busy
            onClicked: {
                if (page.removing) presetSource.save({index:page.indexEditing,delete:true});
                else page.removing = true;
            }
        }
        PageText {
            visible: !page.dirty && !!presetSource.value && !presetSource.value.length
            Layout.fillWidth: true
            text: page.emptyText
            wrapMode: Text.Wrap
            Layout.topMargin: 4
        }
        Repeater {
            model: page.dirty ? [] : (presetSource.value ?? [])
            ActionButton {
                id: row
                required property var modelData
                required property int index
                Layout.fillWidth: true
                implicitHeight: 62
                background: Rectangle { radius: Tokens.radius; color: row.hovered || row.visualFocus ? Tokens.hover : "transparent" }
                enabled: !presetSource.busy && !modelData.readonly
                Accessible.name: main.text + " · " + detail.text
                onClicked: page.edit(row.index)
                contentItem: RowLayout {
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        PageText {
                            id: main
                            text: row.modelData.readonly ? Tr.t("common.only") : page.labelFor(row.modelData)
                            Layout.fillWidth: true
                            color: Tokens.text
                            font.pixelSize: Tokens.body
                            font.weight: Font.Medium
                        }
                        PageText {
                            id: detail
                            text: row.modelData.readonly ? row.modelData.description : page.detailFor(row.modelData)
                            Layout.fillWidth: true
                            font.pixelSize: Tokens.caption
                        }
                    }
                    Glyph { visible: !row.modelData.readonly; kind: "next"; size: 18; ink: Tokens.muted }
                }
            }
        }
    }
}
