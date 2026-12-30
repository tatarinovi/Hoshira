pragma ComponentBehavior: Bound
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
                    page.issue = data.error?.code === "usage" ? "Обновите CLI Hoshira для управления звуком."
                        : data.error?.message || "Не удалось получить список устройств.";
                    return;
                }
                page.devices = data.devices;
                page.pending = ({});
                page.loaded = true;
            } catch (_) {
                page.issue = "Проверьте доступность Hoshira и PipeWire.";
            }
        }
    }
    SettingsGroup {
        heading: "Доступ к устройствам"
        icon: "settings"
        description: "Выберите устройства ALSA для всех ваших приложений. Bluetooth и виртуальные устройства здесь не показаны."
        PageText {
            visible: page.hasChanges
            text: "Перезапуск WirePlumber может прервать запись и воспроизведение"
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
                text: page.busy ? "Подождите…" : "Применить · " + page.changes
                onClicked: page.request(true)
            }
            ActionButton {
                text: page.hasChanges ? "Отменить" : page.busy ? "Загрузка…" : "Обновить"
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
            heading: modelData === "output" ? "Выходы" : "Входы"
            icon: modelData === "output" ? "sound" : "mic"
            description: !rows.length ? "Нет доступных устройств" :
                rows.every(d => !(page.pending[d.id] ?? d.enabled))
                    ? (modelData === "output" ? "Все выходы ALSA отключены" : "Все входы ALSA отключены") : ""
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
