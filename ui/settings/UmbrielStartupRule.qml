pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: rule
    required property var local
    required property var inherited
    required property var monitors
    required property string listedOutput
    required property int limit
    signal accepted(var rows)
    Layout.fillWidth: true
    visible: editing !== -2
    spacing: 10

    property int editing: -2
    property bool named: true
    property int position: 1
    property bool persistent: true
    property string mode: ""
    readonly property string name: named ? label.text : ""
    readonly property string output: monitor.text.trim()
    readonly property var original: local[editing] ?? ({})
    readonly property var layouts: [["", Tr.t("common.inherit")], ["scrolling", Tr.t("common.scroll")],
        ["dwindle", Tr.t("common.dwindle")], ["master", Tr.t("common.master")], ["stacking", Tr.t("common.stack")]]
    readonly property string problem: {
        if (!visible) return "";
        if (named && !name.trim()) return Tr.t("umbrielStartupRule.enterName");
        if (!named && position > limit) return Tr.t("umbrielStartupRule.available") + limit + ".";
        if (named && order.text && (!order.acceptableInput || !/^-?[0-9]+$/.test(order.text)))
            return Tr.t("umbrielStartupRule.order100000Until100000");
        if (gap.text && !gap.acceptableInput) return Tr.t("umbrielStartupRule.value0Until500");
        if (named && listedOutput && output && listedOutput.toLowerCase() !== output.toLowerCase())
            return Tr.t("umbrielStartupRule.assignedToMonitor") + listedOutput + Tr.t("umbrielStartupRule.inListSuffix");
        const duplicate = row => named ? row.name === name
            : row.index === position && (row.output ?? "").toLowerCase() === output.toLowerCase();
        if (inherited.some(duplicate)) return Tr.t("umbrielStartupRule.alreadySet");
        if (local.some((row, i) => i !== editing && duplicate(row)))
            return named ? Tr.t("umbrielStartupRule.name") : Tr.t("umbrielStartupRule.existsRule");
        return "";
    }

    function open(index: int, byName: bool): void {
        editing = index;
        named = byName;
        label.text = original.name ?? "";
        position = original.index ?? 1;
        monitor.text = original.home_output ?? original.output ?? "";
        order.text = String(original.order ?? "");
        persistent = original.persistent ?? true;
        mode = original.layout?.mode ?? "";
        gap.text = String(original.layout?.gap ?? "");
        if (named) label.forceActiveFocus();
    }
    function accept(): void {
        if (!visible || !enabled || problem) return;
        const entry = Object.assign({}, original);
        const key = named ? "home_output" : "output";
        if (output) entry[key] = output;
        else delete entry[key];
        if (named) {
            entry.name = name;
            if (!persistent || original.persistent !== undefined) entry.persistent = persistent;
            if (order.text) entry.order = Number(order.text);
            else delete entry.order;
        } else entry.index = position;
        const layout = Object.assign({}, original.layout ?? {});
        if (mode) layout.mode = mode;
        else delete layout.mode;
        if (gap.text) layout.gap = Number(gap.text);
        else delete layout.gap;
        if (Object.keys(layout).length) entry.layout = layout;
        else delete entry.layout;
        const rows = local.slice();
        rows[editing < 0 ? rows.length : editing] = entry;
        editing = -2;
        accepted(rows);
    }
    onLocalChanged: editing = -2
    onEnabledChanged: if (!enabled) editing = -2

    PageText {
        heading: true
        text: rule.named ? Tr.t("umbrielStartupRule.namedDesktop") : Tr.t("common.ruleByNumber")
    }
    Field {
        id: label
        objectName: "umbrielWorkspaceName"
        Layout.fillWidth: true
        visible: rule.named
        placeholderText: Tr.t("common.desktopName")
        Accessible.name: placeholderText
    }
    SettingRange {
        visible: !rule.named
        title: Tr.t("umbrielStartupRule.position")
        minimum: 1
        maximum: 64
        current: rule.position
        resetValue: rule.original.index ?? 1
        onEdited: value => rule.position = value
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: rule.named ? Tr.t("umbrielStartupRule.monitor") : Tr.t("umbrielStartupRule.limitToMonitor")
    }
    Field {
        id: monitor
        objectName: "umbrielRuleOutput"
        Layout.fillWidth: true
        placeholderText: rule.named ? rule.listedOutput || Tr.t("common.automatic") : Tr.t("common.allMonitors")
        Accessible.name: rule.named ? Tr.t("umbrielStartupRule.monitor") : Tr.t("umbrielStartupRule.monitorRules")
    }
    Flow {
        id: list
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: ["", ...rule.monitors]
            ActionButton {
                required property string modelData
                width: Math.min(implicitWidth, list.width)
                text: modelData || (rule.named ? Tr.t("umbrielStartupRule.without") : Tr.t("common.allMonitors"))
                selected: modelData === rule.output
                onClicked: monitor.text = modelData
            }
        }
    }
    SettingToggle {
        visible: rule.named
        text: Tr.t("common.keepEmptyDesktop")
        current: rule.persistent
        resetValue: rule.original.persistent ?? true
        resetHint: Tr.t("umbrielStartupRule.originalValue")
        onEdited: state => rule.persistent = state
    }
    RowLayout {
        Layout.fillWidth: true
        visible: rule.named
        PageText { text: Tr.t("umbrielStartupRule.order"); color: Tokens.text; font.pixelSize: Tokens.body }
        Field {
            id: order
            objectName: "umbrielRuleOrder"
            Layout.fillWidth: true
            placeholderText: Tr.t("umbrielStartupRule.asListed")
            Accessible.name: Tr.t("umbrielStartupRule.order")
            validator: IntValidator { bottom: -100000; top: 100000; locale: "C" }
        }
    }
    SettingChoices {
        title: Tr.t("common.windowPlacement")
        options: rule.layouts
        current: rule.mode
        initial: rule.original.layout?.mode ?? ""
        onChosen: value => rule.mode = value
    }
    RowLayout {
        Layout.fillWidth: true
        PageText { text: Tr.t("common.windowGap"); color: Tokens.text; font.pixelSize: Tokens.body }
        Field {
            id: gap
            objectName: "umbrielRuleGap"
            Layout.fillWidth: true
            placeholderText: Tr.t("common.inherit")
            Accessible.name: Tr.t("common.windowGap")
            validator: IntValidator { bottom: 0; top: 500; locale: "C" }
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: rule.problem || (rule.named && rule.editing >= 0
            ? Tr.t("umbrielStartupRule.checkListMonitorRulesWindows") : "")
        visible: !!text
        color: rule.problem ? Tokens.warning : Tokens.muted
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        ActionButton { text: Tr.t("common.cancel"); onClicked: rule.editing = -2 }
        ActionButton {
            text: rule.editing < 0 ? Tr.t("common.backToList") : Tr.t("common.done")
            selected: true
            enabled: !rule.problem
            onClicked: rule.accept()
        }
    }
}
