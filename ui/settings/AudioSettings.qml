pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    property var devices: []
    property var pending: ({})
    property string issue: ""
    property bool loaded: false
    readonly property bool busy: task.running
    readonly property int changes: Object.keys(pending).length
    readonly property bool hasChanges: changes > 0
    spacing: 16

    function edit(device: var, enabled: bool): void {
        const next = Object.assign({}, pending);
        if (enabled === device.enabled) delete next[device.id];
        else next[device.id] = enabled;
        pending = next;
    }
    function request(apply: bool): void {
        if (busy || !link.executable) return;
        issue = "";
        task.command = [link.executable, "--json", "audio"].concat(
            apply ? ["apply", JSON.stringify(pending)] : ["list"]);
        task.running = true;
    }
    Component.onCompleted: request(false)
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => {
            try {
                const data = JSON.parse(reply.text);
                if (code || !data.ok || !Array.isArray(data.devices)) {
                    page.issue = data.error?.code === "usage" ? Tr.t("audioSettings.cliHoshiraControls")
                        : data.error?.message || Tr.t("audioSettings.failedGetListDevices");
                    return;
                }
                page.devices = data.devices;
                page.pending = ({});
                page.loaded = true;
            } catch (_) {
                page.issue = Tr.t("audioSettings.checkAccessibilityHoshiraPipewire");
            }
        }
    }
    SettingsGroup {
        heading: Tr.t("audioSettings.accessDevices")
        icon: "settings"
        description: Tr.t("audioSettings.selectDevicesAlsaAppsBluetooth")
        PageText {
            visible: page.hasChanges
            text: Tr.t("audioSettings.wireplumberRecordingPlayback")
            Layout.fillWidth: true
            color: Tokens.warning
            wrapMode: Text.Wrap
        }
        PageText {
            visible: !!text
            text: page.issue
            color: Tokens.warning
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        RowLayout {
            spacing: 8
            ActionButton {
                objectName: "applyAudio"
                visible: page.hasChanges
                enabled: page.hasChanges && !page.busy
                selected: enabled
                text: page.busy ? Tr.t("audioSettings.pleaseWait") : Tr.t("audioSettings.apply") + page.changes
                onClicked: page.request(true)
            }
            ActionButton {
                text: page.hasChanges ? Tr.t("common.cancelAction") : page.busy ? Tr.t("common.loading") : Tr.t("common.refresh")
                enabled: !page.busy
                onClicked: {
                    if (page.hasChanges) page.pending = ({});
                    else page.request(false);
                }
            }
        }
    }
    Repeater {
        model: ["output", "input"]
        SettingsGroup {
            id: group
            required property string modelData
            readonly property var rows: page.devices.filter(d => d.direction === modelData)
            visible: page.loaded
            heading: modelData === "output" ? Tr.t("common.outputs") : Tr.t("common.inputs")
            icon: modelData === "output" ? "sound" : "mic"
            description: !rows.length ? Tr.t("audioSettings.noAvailableDevices") :
                rows.every(d => !(page.pending[d.id] ?? d.enabled))
                    ? (modelData === "output" ? Tr.t("audioSettings.outputsAlsa") : Tr.t("audioSettings.inputsAlsa")) : ""
            Repeater {
                model: group.rows
                SettingToggle {
                    required property var modelData
                    objectName: modelData.id
                    enabled: !page.busy
                    text: modelData.label
                    resetValue: true
                    current: page.pending[modelData.id] ?? modelData.enabled
                    onEdited: value => page.edit(modelData, value)
                }
            }
        }
    }
}
