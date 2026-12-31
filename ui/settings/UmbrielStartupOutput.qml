pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

SettingsGroup {
    id: group
    required property var source
    required property var monitors
    required property var rules
    required property string listedOutput
    heading: Tr.t("umbrielStartupOutput.desktopsOnMonitor")
    icon: "monitor"
    description: Tr.t("umbrielStartupOutput.selectMonitorEnterNameUmbriel")

    property string selectedOutput: ""
    readonly property string output: selectedOutput || monitors[0] || ""
    readonly property var inventory: output ? source.get(path("workspaces"), "dynamic") : "dynamic"
    readonly property var names: Array.isArray(inventory) ? inventory : []
    readonly property string mode: Array.isArray(inventory) ? "list" : typeof inventory === "number" ? "fixed" : inventory
    readonly property bool dynamicOnly: !!output && source.inherited(path("min_workspaces"), 0) > 0
    readonly property int lastPosition: Math.max(1, ...rules.filter(r =>
        r.index && r.output && r.output.toLowerCase() === output.toLowerCase()).map(r => r.index))
    readonly property string name: input.text
    property int editing: -1
    property bool creating: false
    readonly property string problem: {
        if (!name.trim()) return "";
        if (names.some((n, i) => i !== editing && n === name)) return Tr.t("umbrielStartupOutput.nameList");
        if (listedOutput && listedOutput !== output) return Tr.t("umbrielStartupOutput.name") + listedOutput + ".";
        const home = rules.find(r => r.name === name)?.home_output;
        if (home && home.toLowerCase() !== output.toLowerCase()) return Tr.t("umbrielStartupOutput.monitorSet") + home;
        return "";
    }
    function path(key: string): var { return ["output", output, key]; }
    function change(key: string, value: var, fallback: var): void {
        if (!output) return;
        if (value === source.inherited(path(key), fallback)) source.reset(path(key));
        else source.set(path(key), value);
    }
    function setInventory(value: var): void {
        const reset = value === undefined;
        if (reset) value = source.inherited(path("workspaces"), "dynamic");
        if (value !== "dynamic") {
            if (dynamicOnly) return;
            // Даже явное min_workspaces = 1 недопустимо вне динамического режима.
            if (source.has(path("min_workspaces"))) source.reset(path("min_workspaces"));
        }
        if (reset) source.reset(path("workspaces"));
        else change("workspaces", value, "dynamic");
    }
    function clearEditor(): void {
        creating = false;
        editing = -1;
        input.clear();
    }
    function applyName(): void {
        if (!enabled || !output || !name.trim() || problem || (editing < 0 && names.length >= 64)) return;
        const next = names.slice();
        next[editing < 0 ? next.length : editing] = name;
        setInventory(next);
        clearEditor();
    }
    onOutputChanged: clearEditor()
    onInventoryChanged: clearEditor()
    onEnabledChanged: if (!enabled) clearEditor()

    Flow {
        id: choices
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: group.monitors
            ActionButton {
                required property string modelData
                width: Math.min(implicitWidth, choices.width)
                text: modelData
                selected: group.output === modelData
                onClicked: group.selectedOutput = modelData
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Field {
            id: custom
            objectName: "umbrielOutputId"
            Layout.fillWidth: true
            placeholderText: group.output || Tr.t("common.exampleDp1")
            Accessible.name: Tr.t("umbrielStartupOutput.otherMonitor")
            onAccepted: if (text.trim()) choose.click()
        }
        ActionButton {
            id: choose
            text: Tr.t("common.choose")
            enabled: !!custom.text.trim()
            onClicked: {
                const value = custom.text.trim();
                group.selectedOutput = group.monitors.find(m => m.toLowerCase() === value.toLowerCase()) ?? value;
                custom.clear();
            }
        }
    }
    ColumnLayout {
        visible: !!group.output
        Layout.fillWidth: true
        spacing: 10
        PageText {
            heading: true
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: group.output
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["dynamic", Tr.t("umbrielStartupOutput.dynamic")], ["fixed", Tr.t("umbrielStartupOutput.fixed")],
                    ["global", Tr.t("umbrielStartupOutput.global")], ["list", Tr.t("umbrielStartupOutput.list")]]
                ActionButton {
                    required property var modelData
                    text: modelData[1]
                    enabled: !group.dynamicOnly || modelData[0] === "dynamic"
                    selected: modelData[0] === (group.creating ? "list" : group.mode)
                    onClicked: {
                        if (selected) return;
                        group.clearEditor();
                        const mode = modelData[0];
                        if (mode === group.mode) return;
                        if (mode === "list") {
                            group.creating = true;
                            input.forceActiveFocus();
                        } else group.setInventory(mode === "fixed" ? group.lastPosition : mode);
                    }
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: !!text
            color: Tokens.warning
            text: group.dynamicOnly ? Tr.t("umbrielStartupOutput.minimumAvailableOnly")
                : group.output && group.mode === "dynamic" && group.source.has(group.path("min_workspaces"))
                    ? Tr.t("umbrielStartupOutput.modeLocalMinimum")
                : group.mode === "list" && group.names.length < group.lastPosition
                    ? Tr.t("umbrielStartupOutput.rulesNeedList") + group.lastPosition + "."
                : ""
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: group.creating ? Tr.t("umbrielStartupOutput.mode")
                : group.mode === "list" ? Tr.t("umbrielStartupOutput.monitorOrderDeleteLast")
                : group.mode === "global" ? Tr.t("umbrielStartupOutput.onlyUmbriel")
                : group.mode === "fixed" ? Tr.t("umbrielStartupOutput.withoutWindows")
                : Tr.t("umbrielStartupOutput.alwaysExists")
        }
        SettingRange {
            visible: !group.creating && (group.mode === "dynamic" || group.mode === "fixed")
            readonly property bool fixed: group.mode === "fixed"
            readonly property string key: fixed ? "workspaces" : "min_workspaces"
            readonly property var base: group.output ? group.source.inherited(group.path(key), 1) : 1
            title: fixed ? Tr.t("umbrielStartupOutput.desktopCount") : Tr.t("umbrielStartupOutput.minimum")
            current: fixed ? group.inventory : group.output ? group.source.get(group.path(key), 1) : 1
            minimum: fixed ? group.lastPosition : 1
            maximum: 64
            resetValue: typeof base === "number" ? Math.max(base, minimum) : minimum
            onEdited: value => fixed ? group.setInventory(value) : group.change(key, value, 1)
        }
        ColumnLayout {
            visible: group.creating || group.mode === "list"
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: group.names
                UmbrielStartupRow {
                    entries: group.names
                    title: modelData
                    onChanged: values => group.setInventory(values.length ? values : "global")
                    onEdit: {
                        group.editing = index;
                        input.text = modelData;
                        input.forceActiveFocus();
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Field {
                    id: input
                    objectName: "umbrielOutputWorkspace"
                    Layout.fillWidth: true
                    placeholderText: Tr.t("common.desktopName")
                    Accessible.name: Tr.t("umbrielStartupOutput.nameListMonitor")
                    onAccepted: group.applyName()
                }
                ActionButton {
                    visible: group.editing >= 0 || group.creating
                    text: Tr.t("common.cancel")
                    onClicked: group.clearEditor()
                }
                ActionButton {
                    text: group.editing < 0 ? Tr.t("umbrielStartupOutput.addName") : Tr.t("umbrielStartupOutput.rename")
                    selected: true
                    enabled: !group.problem && !!group.name.trim() && (group.editing >= 0 || group.names.length < 64)
                    onClicked: group.applyName()
                }
            }
            PageText {
                visible: !!text
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Tokens.warning
                text: group.problem || (group.names.length >= 64 ? Tr.t("umbrielStartupOutput.more64Monitor") : "")
            }
        }
        ActionButton {
            visible: !!group.output && group.source.has(group.path("workspaces"))
            text: Tr.t("umbrielStartupOutput.removeLocalModeList")
            onClicked: group.setInventory(undefined)
        }
        SettingChoices {
            title: Tr.t("umbrielStartupOutput.directionSwitch")
            options: [["vertical", Tr.t("common.vertical")], ["horizontal", Tr.t("common.horizontal")]]
            current: group.output ? group.source.get(group.path("workspace_axis"), "vertical") : "vertical"
            initial: group.output ? group.source.inherited(group.path("workspace_axis"), "vertical") : "vertical"
            onChosen: value => group.change("workspace_axis", value, "vertical")
        }
        SettingToggle {
            text: Tr.t("umbrielStartupOutput.toggle")
            current: !!group.output && group.source.get(group.path("cyclic_workspaces"), false)
            resetValue: !!group.output && group.source.inherited(group.path("cyclic_workspaces"), false)
            resetHint: Tr.t("common.removeLocal")
            onEdited: state => group.change("cyclic_workspaces", state, false)
        }
    }
}
