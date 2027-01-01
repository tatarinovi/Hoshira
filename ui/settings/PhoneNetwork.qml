pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../i18n/Tr.js" as Tr

SettingsGroup {
    id: group
    signal devices()
    property bool active: false
    property bool failed: false
    readonly property bool busy: change.running || status.running || settle.running
    heading: "Hoshira Connect"
    icon: "phone"
    description: Tr.t("phone.networkHint")
    Component.onCompleted: status.running = true
    Process {
        id: change
        command: ["systemctl", "--user", group.active ? "stop" : "start", "hoshira-connect.service"]
        onExited: code => {
            group.failed = code !== 0;
            settle.restart();
        }
    }
    Timer { id: settle; interval: 400; onTriggered: status.running = true }
    Process {
        id: status
        command: ["systemctl", "--user", "is-active", "hoshira-connect.service"]
        stdout: StdioCollector { id: output }
        onExited: code => {
            group.active = code === 0 && output.text.trim() === "active";
            if (output.text.trim() === "failed") group.failed = true;
        }
    }
    RowLayout {
        Layout.fillWidth: true
        ActionButton {
            objectName: "phoneDevices"
            text: Tr.t("phone.devices")
            onClicked: group.devices()
        }
        Item { Layout.fillWidth: true }
        QuickSwitch {
            objectName: "phoneService"
            text: group.heading
            enabled: !group.busy
            checkedState: group.active
            onClicked: change.running = true
        }
    }
    PageText {
        visible: group.failed
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Tokens.warning
        text: Tr.t("phone.unitFailure")
    }
}
