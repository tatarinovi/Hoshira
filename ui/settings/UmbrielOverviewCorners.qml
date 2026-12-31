pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

SettingsGroup {
    id: corners
    required property var source
    heading: Tr.t("common.hotCorners")
    icon: "input"
    description: Tr.t("umbrielOverviewCorners.actions")
    readonly property var positions: [
        ["top_left", Tr.t("common.leftTop")], ["top_right", Tr.t("common.rightTop")],
        ["bottom_left", Tr.t("common.leftBottom")], ["bottom_right", Tr.t("common.rightBottom")]
    ]
    readonly property var actions: [
        ["overview-open", Tr.t("common.desktopOverview")], ["overview-open spread", Tr.t("common.overviewSpread")],
        ["workspace-focus-last", Tr.t("umbrielOverviewCorners.workspaceFocusLast")], ["scratchpad-toggle", Tr.t("umbrielOverviewCorners.scratchpadToggle")],
        ["cheatsheet-open", Tr.t("umbrielOverviewCorners.cheatsheetOpen")]
    ]
    property int selectedIndex: 0
    readonly property string prefix: "hot_corners." + positions[selectedIndex][0] + "."
    readonly property bool active: source.get(prefix + "enabled", false)
    readonly property string command: source.get(prefix + "action", "")
    readonly property bool custom: !!command && !label(command)
    property bool editing: false
    onSelectedIndexChanged: editing = false

    function label(action: string): string {
        return actions.find(entry => entry[0] === action)?.[1] ?? "";
    }
    function write(name: string, value: var, fallback: var): void {
        const path = prefix + name;
        if (value === source.inherited(path, fallback)) source.reset(path);
        else source.set(path, value);
    }
    function choose(action: string): void {
        editing = false;
        if (action) write("action", action, "");
        write("enabled", !!action, false);
    }
    function restore(): void {
        editing = false;
        for (const name of ["enabled", "action", "delay_ms"]) source.reset(prefix + name);
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        rowSpacing: 8
        columnSpacing: 8
        Repeater {
            model: corners.positions
            ActionButton {
                id: corner
                required property int index
                required property var modelData
                readonly property string path: "hot_corners." + modelData[0] + "."
                readonly property string actionName: corners.source.get(path + "action", "")
                readonly property bool assigned: corners.source.get(path + "enabled", false) && !!actionName
                readonly property string detail: assigned ? (corners.label(actionName) || Tr.t("umbrielOverviewCorners.customAction")) : Tr.t("common.offMasculine")
                objectName: "corner-" + modelData[0]
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                implicitHeight: titleBlock.implicitHeight + 20
                selected: index === corners.selectedIndex
                text: modelData[1]
                Accessible.name: text + " · " + detail
                onClicked: corners.selectedIndex = index
                contentItem: RowLayout {
                    spacing: 8
                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 20
                        color: "transparent"
                        border.color: corner.selected ? Tokens.accent : Tokens.divider
                        radius: 4
                        Rectangle {
                            x: corner.index % 2 === 0 ? 3 : parent.width - width - 3
                            y: corner.index < 2 ? 3 : parent.height - height - 3
                            width: 6
                            height: 6
                            radius: 3
                            color: corner.assigned ? Tokens.accent : Tokens.muted
                        }
                    }
                    ColumnLayout {
                        id: titleBlock
                        Layout.fillWidth: true
                        spacing: 2
                        PageText { Layout.fillWidth: true; text: corner.text; color: Tokens.text; font.weight: Font.Medium }
                        PageText { Layout.fillWidth: true; text: corner.detail; color: corner.assigned ? Tokens.accent : Tokens.muted }
                    }
                    PageText {
                        visible: corner.assigned && corner.width > 292
                        text: corners.source.get(corner.path + "delay_ms", 500) + Tr.t("common.millisecondsSuffix")
                        font.family: Tokens.numberFont
                    }
                }
            }
        }
    }

    RowLayout {
        PageText {
            Layout.fillWidth: true
            text: Tr.t("umbrielOverviewCorners.actionPrefix") + corners.positions[corners.selectedIndex][1]
            font.pixelSize: Tokens.body
            color: Tokens.text
        }
        ResetButton {
            objectName: "corner-reset"
            field: corners.positions[corners.selectedIndex][1]
            enabled: ["enabled", "action", "delay_ms"].some(name => corners.source.has(corners.prefix + name))
            onClicked: corners.restore()
        }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 6
        ActionButton {
            objectName: "corner-off"
            text: Tr.t("common.poweroff")
            selected: !corners.active && !corners.editing
            onClicked: corners.choose("")
        }
        Repeater {
            model: corners.actions
            ActionButton {
                required property var modelData
                objectName: "corner-" + modelData[0]
                text: modelData[1]
                selected: !corners.editing && corners.active && corners.command === modelData[0]
                onClicked: corners.choose(modelData[0])
            }
        }
        ActionButton {
            objectName: "corner-custom"
            text: Tr.t("umbrielOverviewCorners.customAction")
            selected: corners.editing || (corners.custom && corners.active)
            onClicked: {
                corners.editing = true;
                if (corners.custom) corners.write("enabled", true, false);
                customField.forceActiveFocus();
                customField.selectAll();
            }
        }
    }
    Field {
        id: customField
        objectName: "corner-input"
        property bool cleared: false
        visible: corners.editing || corners.custom
        enabled: corners.editing || corners.active
        Layout.fillWidth: true
        Accessible.name: Tr.t("common.actionUmbriel")
        placeholderText: Tr.t("umbrielOverviewCorners.actionUmbrielExampleWindowFocus")
        text: cleared ? "" : corners.command
        onActiveFocusChanged: if (!activeFocus) cleared = false
        onTextEdited: {
            const value = text;
            corners.editing = true;
            cleared = !value.trim();
            if (!cleared) corners.write("action", value, "");
            else corners.source.reset(corners.prefix + "action");
            corners.write("enabled", !cleared, false);
        }
    }
    MotionValue {
        objectName: "corner-delay"
        visible: corners.active && !!corners.command
        title: Tr.t("common.delay")
        minimum: 0
        maximum: 10000
        step: 50
        suffix: Tr.t("common.millisecondsSuffix")
        current: corners.source.get(corners.prefix + "delay_ms", 500)
        resetValue: corners.source.inherited(corners.prefix + "delay_ms", 500)
        onEdited: value => corners.write("delay_ms", value, 500)
    }
}
