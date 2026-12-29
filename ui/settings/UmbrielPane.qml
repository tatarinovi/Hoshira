pragma ComponentBehavior: Bound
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
    property string shortcutTarget: ""
    property string ruleTarget: ""
    property string query: ""
    readonly property bool dirty: file.dirty || !!pane.editorItem?.editing || !!pane.editorItem?.dirty
    readonly property string validationError: pane.editorItem?.validationError ?? ""
    readonly property alias config: file
    readonly property var editorItem: editor.item
    readonly property string editorName: ({
        4:"UmbrielDisplays", 5:"UmbrielGeometry", 6:"UmbrielShortcuts", 7:"UmbrielEffects",
        11:"UmbrielInput", 12:"UmbrielWindowRules", 13:"UmbrielWorkspaces",
        14:"UmbrielAutostart", 20:"UmbrielMotion"
    })[section] ?? Nav.pages[section][3]
    spacing: 14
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
            if (pane.section === Nav.umbrielAdvanced) props.query = pane.query;
            setSource(Qt.resolvedUrl(pane.editorName + ".qml"), props);
        }
    }
    onTabChanged: if (section === 11 && pane.editorItem && pane.editorItem.tab !== tab) pane.editorItem.tab = tab
    onQueryChanged: if (section === Nav.umbrielAdvanced && pane.editorItem) pane.editorItem.query = query
    Connections {
        target: pane.section === 11 ? pane.editorItem : null
        function onTabChanged(): void { pane.tab = pane.editorItem.tab; }
    }
    Connections {
        target: editor
        function onLoaded(): void { if (pane.section === 11) pane.editorItem.tab = pane.tab; }
    }
    PageText {
        visible: editor.status === Loader.Error
        text: "Не удалось открыть раздел Umbriel."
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
