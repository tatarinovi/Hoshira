pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"

SettingsGroup {
    id: editor
    required property string executable
    property var saved: ({})
    property var changes: ({})
    readonly property bool dirty: Object.keys(changes).length !== 0
    readonly property bool busy: job.running
    readonly property bool animationsOn: changes.enabled ?? saved.motion_enabled ?? true
    readonly property real speed: changes.speed ?? saved.speed ?? 1
    property string issue: ""
    property string feedback: ""
    readonly property var names: ({
        "workspace-switch": Tr.t("common.switchDesktop"), "window-open": Tr.t("compositorMotion.openingWindows"),
        "window-close": Tr.t("compositorMotion.closeWindow"), "horizontal-view-movement": Tr.t("common.horizontalScroll"),
        "window-movement": Tr.t("compositorMotion.windows"), "window-resize": Tr.t("compositorMotion.sizeWindows"),
        "config-notification-open-close": Tr.t("compositorMotion.config"), "screenshot-ui-open": Tr.t("compositorMotion.screenshotScreen"),
        "overview-open-close": Tr.t("common.overview"), "recent-windows-close": Tr.t("compositorMotion.closeWindowList"),
        "focus-ring": Tr.t("common.focusOutline")
    })
    heading: Tr.t("common.windowMotion")
    icon: "window"
    description: Tr.t("compositorMotion.parameters") + (saved.biri ? "Biri" : "Niri") + Tr.t("compositorMotion.resetValueCfgAnimationKdl")

    function run(apply: bool): void {
        if (busy || !executable) return;
        issue = "";
        feedback = "";
        job.command = apply ? [executable,"effects","set",saved.revision,"motion",JSON.stringify(changes)]
                            : [executable,"effects","get"];
        job.running = true;
    }
    function edit(name: string, key: string, original: var, value: var): void {
        const next = Object.assign({}, changes);
        const entry = name ? Object.assign({}, next[name] ?? {}) : next;
        if (value === original) delete entry[key];
        else entry[key] = value;
        if (name) {
            if (Object.keys(entry).length) next[name] = entry;
            else delete next[name];
        }
        changes = next;
        feedback = "";
    }
    Component.onCompleted: run(false)
    Process {
        id: job
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text);
                    if (!reply.ok) {
                        editor.issue = reply.error.message;
                        return;
                    }
                    if (!reply.motion_controls) {
                        editor.issue = Tr.t("compositorMotion.cliHoshira");
                        return;
                    }
                    editor.saved = reply;
                    editor.changes = {};
                    if (job.command[2] === "set") editor.feedback = Tr.t("common.changesSaved");
                } catch (e) { editor.issue = Tr.t("compositorMotion.failedReadParameters"); }
            }
        }
    }
    ColumnLayout {
        visible: !!editor.saved.revision
        enabled: !editor.busy
        Layout.fillWidth: true
        spacing: 8
        MotionPresets {
            current: editor.animationsOn ? Math.round(editor.speed * 100) : 0
            onChosen: percent => {
                editor.edit("", "enabled", editor.saved.motion_enabled, percent !== 0);
                if (percent) editor.edit("", "speed", editor.saved.speed, percent / 100);
            }
        }
        SettingToggle {
            text: Tr.t("common.animations")
            current: editor.animationsOn
            resetValue: editor.saved.motion_enabled ?? true
            resetHint: Tr.t("compositorMotion.value")
            onEdited: state => editor.edit("", "enabled", resetValue, state)
        }
        MotionValue {
            objectName: "slowdown"
            title: Tr.t("compositorMotion.durationMultiplier")
            current: editor.speed
            resetValue: editor.saved.speed ?? 1
            resetHint: Tr.t("common.onOpenPrefix") + resetValue
            minimum: 0.2
            maximum: 3
            step: 0.05
            decimals: 2
            suffix: "×"
            onEdited: value => editor.edit("", "speed", resetValue, value)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("compositorMotion.fields")
        }
        Repeater {
            model: [Tr.t("common.windows"), Tr.t("compositorMotion.workspacesOverview")]
            ColumnLayout {
                id: block
                required property int index
                required property string modelData
                readonly property var rows: (editor.saved.motion_controls ?? []).filter(row =>
                    (row.name.startsWith("window-") || row.name === "focus-ring") === (index === 0))
                property bool expanded: false
                Layout.fillWidth: true
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    ActionButton {
                        objectName: "compositor-group-" + block.index
                        text: block.modelData + " · " + block.rows.length
                        selected: block.expanded
                        onClicked: block.expanded = !block.expanded
                    }
                    ActionButton {
                        text: Tr.t("compositorMotion.enable")
                        onClicked: block.rows.forEach(row => editor.edit(row.name, "enabled", row.enabled, true))
                    }
                    ActionButton {
                        text: Tr.t("compositorMotion.poweroff")
                        onClicked: block.rows.forEach(row => editor.edit(row.name, "enabled", row.enabled, false))
                    }
                }
                Repeater {
                    model: block.expanded ? block.rows : []
                    ColumnLayout {
                        id: entry
                        required property var modelData
                        readonly property string name: modelData.name
                        readonly property var patch: editor.changes[name] ?? ({})
                        Layout.fillWidth: true
                        SettingToggle {
                            objectName: entry.name
                            text: editor.names[entry.name]
                            current: entry.patch.enabled ?? resetValue
                            resetValue: entry.modelData.enabled
                            resetHint: Tr.t("compositorMotion.value")
                            onEdited: state => editor.edit(entry.name, "enabled", resetValue, state)
                        }
                        Repeater {
                            model: [
                                entry.modelData.kind === "spring" ? ["value",Tr.t("common.stiffness"),1,5000,1,0,""] : ["value",Tr.t("common.duration"),0,3000,1,0,Tr.t("common.millisecondsSuffix")],
                                ["damping",Tr.t("common.damping"),0.1,3,0.01,3,""],
                                ["epsilon",Tr.t("compositorMotion.epsilon"),0.000001,0.1,0.000001,6,""]
                            ].filter(item => entry.modelData[item[0]] !== undefined)
                            MotionValue {
                                required property var modelData
                                objectName: entry.name + "-" + modelData[0]
                                title: modelData[1]
                                minimum: modelData[2]
                                maximum: modelData[3]
                                step: modelData[4]
                                decimals: modelData[5]
                                suffix: modelData[6]
                                current: entry.patch[modelData[0]] ?? resetValue
                                resetValue: entry.modelData[modelData[0]]
                                resetHint: Tr.t("common.onOpenPrefix") + resetValue + suffix
                                onEdited: value => editor.edit(entry.name, modelData[0], resetValue, value)
                            }
                        }
                        Loader {
                            Layout.fillWidth: true
                            active: !!entry.modelData.curve
                            visible: active
                            sourceComponent: SettingChoices {
                                title: Tr.t("compositorMotion.curve")
                                options: [["linear",Tr.t("common.linear")],["ease-out-quad",Tr.t("compositorMotion.easeOutQuad")],["ease-out-cubic",Tr.t("compositorMotion.easeOutCubic")],["ease-out-expo",Tr.t("compositorMotion.easeOutExpo")]]
                                initial: entry.modelData.curve
                                current: entry.patch.curve ?? initial
                                onChosen: value => editor.edit(entry.name, "curve", initial, value)
                            }
                        }
                    }
                }
            }
        }
    }
    PageText {
        Layout.fillWidth: true
        visible: !!text
        wrapMode: Text.Wrap
        text: editor.issue || (editor.dirty ? Tr.t("common.exists") : editor.feedback)
        color: editor.issue ? Tokens.warning : Tokens.muted
    }
    RowLayout {
        Layout.alignment: Qt.AlignRight
        ActionButton { text: Tr.t("common.refresh"); enabled: !editor.busy && !editor.dirty; onClicked: editor.run(false) }
        ActionButton { text: Tr.t("common.cancelAction"); enabled: !editor.busy && editor.dirty; onClicked: editor.changes = {} }
        ActionButton {
            objectName: "apply-motion"
            text: Tr.t("common.apply")
            selected: true
            enabled: !editor.busy && editor.dirty
            onClicked: editor.run(true)
        }
    }
}
