pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../services"
import "../design"
import "Navigation.js" as Nav

// One draft and one revision per open page. Existing Hoshira preferences
// (e.g. shell animations) keep their own instantaneous IPC bindings.
ColumnLayout {
    id: pane
    required property CoreLink link
    required property int section
    property int tab: 0
    readonly property bool hasTabs: Nav.hasTabs(section, true)
    property string shortcutTarget: ""
    property string ruleTarget: ""
    property string query: ""
    readonly property bool dirty: file.dirty || (section === 6 && !!editorItem?.editing)
        || (section === 12 && !!editorItem?.creating) || (section === 14 && !!editorItem?.opened)
    readonly property string validationError: pane.editorItem?.validationError ?? ""
    readonly property alias config: file
    readonly property var editorItem: editor.item
    readonly property string editorName: ({
        4:"UmbrielDisplays", 5:"UmbrielGeometry", 6:"UmbrielShortcuts", 7:"UmbrielEffects",
        11:"UmbrielInput", 12:"UmbrielWindowRules", 13:"UmbrielWorkspaces",
        14:"UmbrielAutostart", 20:"UmbrielMotion"
    })[section] ?? Nav.pages[section][3]
    spacing: 16
    UmbrielFile {
        id: file
        executable: pane.link.executable
        needsSchema: pane.section === Nav.umbrielAdvanced
    }
    Loader {
        id: editor
        objectName: "umbrielEditor"
        Layout.fillWidth: true
        enabled: !file.busy && !pane.link.needsUpdate
        active: file.ready && (!file.needsSchema || file.schema.length > 0)
        Component.onCompleted: {
            const props = {source:file, link:pane.link};
            if (pane.section === 6) props.shortcutTarget = Qt.binding(() => pane.shortcutTarget);
            if (pane.section === 12) props.ruleTarget = Qt.binding(() => pane.ruleTarget);
            if (pane.section === Nav.umbrielAdvanced) props.query = Qt.binding(() => pane.query);
            setSource(Qt.resolvedUrl(pane.editorName + ".qml"), props);
        }
    }
    onTabChanged: if (hasTabs && pane.editorItem && pane.editorItem.tab !== tab) pane.editorItem.tab = tab
    Connections {
        target: pane.hasTabs ? pane.editorItem : null
        function onTabChanged(): void { pane.tab = pane.editorItem.tab; }
    }
    Connections {
        target: editor
        function onLoaded(): void { if (pane.hasTabs) pane.editorItem.tab = pane.tab; }
    }
    PageText {
        visible: editor.status === Loader.Error
        text: Tr.t("umbrielPane.failedOpenSectionUmbriel")
        color: Tokens.warning
    }
    Loader {
        Layout.fillWidth: true
        active: pane.section === 11
        sourceComponent: InputDevices { link: pane.link; executable: pane.link.executable; tab: pane.tab }
    }
    Loader {
        Layout.fillWidth: true
        active: pane.section === 20
        sourceComponent: MotionPage { link: pane.link; executable: pane.link.executable }
    }
}
