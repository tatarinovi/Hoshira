pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property Throne throne
    required property CoreLink link
    heading: Tr.t("display.rawline")
    icon: "shield"
    description: Tr.t("rawlineSettings.hoshiraTunProfile")
    Component.onCompleted: throne.inspect()
    RowLayout {
        visible: group.throne.installed
        Layout.fillWidth: true
        spacing: 8
        PageText { Layout.fillWidth: true; color: Tokens.text; font.pixelSize: Tokens.body; text: Tr.t("rawlineSettings.backgroundProcess") }
        QuickSwitch {
            objectName: "rawlineBackground"
            text: Tr.t("rawlineSettings.processRawline")
            checkedState: group.throne.background
            enabled: !group.throne.busy && !writer.running && !(checkedState && group.throne.available && group.throne.active)
            onClicked: group.throne.changeUnit(checkedState ? "stop" : "start")
        }
    }
    RowLayout {
        visible: group.throne.installed
        Layout.fillWidth: true
        spacing: 8
        PageText { Layout.fillWidth: true; color: Tokens.text; font.pixelSize: Tokens.body; text: Tr.t("common.startAtLogin") }
        QuickSwitch {
            objectName: "rawlineAutostart"
            text: Tr.t("rawlineSettings.autostartRawline")
            enabled: !group.throne.busy && !writer.running
            checkedState: group.throne.autostart
            onClicked: group.throne.changeUnit(checkedState ? "disable" : "enable")
        }
    }
    PageText {
        visible: group.throne.installed && group.throne.background
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: group.throne.available && group.throne.active
            ? Tr.t("rawlineSettings.firstVpnProcess")
            : Tr.t("rawlineSettings.openWindowRawlineProcess")
        color: Tokens.muted
    }
    PageText {
        Layout.topMargin: 8
        text: Tr.t("rawlineSettings.localApiEndpoint")
        color: Tokens.text
        font.pixelSize: Tokens.body
    }
    Field {
        id: keyField
        objectName: "rawlineKey"
        Layout.fillWidth: true
        placeholderText: group.throne.needsKey ? Tr.t("rawlineSettings.keyApiRawline") : Tr.t("rawlineSettings.newKeyApi")
        echoMode: TextInput.Password
        passwordMaskDelay: 0
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        enabled: !writer.running && !group.link.needsUpdate
        onAccepted: if (save.enabled) save.click()
        onTextChanged: writer.issue = ""
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        ActionButton {
            id: save
            objectName: "rawlineSave"
            text: Tr.t("common.saveKey")
            enabled: keyField.enabled && !group.throne.busy && !!keyField.text.trim()
            onClicked: {
                if (!/^[A-Za-z0-9_-]{43}$/.test(keyField.text.trim())) {
                    writer.issue = Tr.t("rawlineSettings.onlyKey43WithoutRawlineKey");
                    return;
                }
                writer.running = true;
            }
        }
        ActionButton {
            text: Tr.t("rawlineSettings.check")
            enabled: !group.throne.busy && !writer.running
            onClicked: group.throne.inspect()
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        visible: !!text
        text: writer.issue || group.throne.unitError || group.throne.error || (group.throne.busy ? Tr.t("rawlineSettings.checkingConnection")
            : group.throne.available ? Tr.t("rawlineSettings.apiAvailableVpn") + (group.throne.active ? Tr.t("common.enabledLower") : Tr.t("rawlineSettings.off"))
                + " · TUN " + (group.throne.tunEnabled ? Tr.t("common.enabledLower") : Tr.t("rawlineSettings.off")) : group.throne.installed && !group.throne.background ? Tr.t("rawlineSettings.processStopped") : "")
        color: writer.issue || group.throne.unitError || group.throne.error ? Tokens.warning : Tokens.muted
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: Tr.t("rawlineSettings.keyOnly")
    }
    Process {
        id: writer
        property string issue: ""
        command: [group.link.executable, "rawline", "key"]
        stdinEnabled: true
        onStarted: {
            write(keyField.text.trim() + "\n");
            keyField.clear();
        }
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0) issue = Tr.t("rawlineSettings.failedSaveKeyRawline");
            else group.throne.refresh();
        }
    }
}
