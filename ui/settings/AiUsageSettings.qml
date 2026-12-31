pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

ColumnLayout {
    id: group
    required property CoreLink link
    property AssistantService assistant: null
    readonly property bool master: link.preferences.ai_usage_enabled ?? true
    readonly property bool chat: link.preferences.ai_chatgpt ?? true
    readonly property bool router: link.preferences.ai_openrouter ?? true
    spacing: 16
    SettingsGroup {
        heading: Tr.t("common.limitsPanels")
        icon: "panels"
        SettingToggle {
            objectName: "aiUsageEnabled"
            text: Tr.t("aiUsageSettings.showPanels")
            current: group.master
            resetValue: true
            onEdited: state => group.link.setOption("ai_usage_enabled",state)
        }
        PageText {
            visible: group.master && !group.chat && !group.router
            text: Tr.t("aiUsageSettings.chatgptOpenrouterShowIcon")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        SettingChoices {
            objectName: "aiUsageInterval"
            title: Tr.t("common.frequencyUpdates")
            current: group.link.aiUsageMinutes
            initial: 5
            options: [[1,Tr.t("aiUsageSettings.value1Min")],[5,Tr.t("aiUsageSettings.value5Min")],[15,Tr.t("common.value15Min")],[30,Tr.t("aiUsageSettings.value30Min")],[60,Tr.t("aiUsageSettings.oneHour")],[0,Tr.t("common.manual")]]
            onChosen: value => group.link.send({v: 1, op: "set", key: "ai_usage_minutes", value})
        }
    }
    SettingsGroup {
        heading: Tr.t("display.chatGpt")
        icon: "code"
        SettingToggle {
            objectName: "aiChat"
            text: Tr.t("aiUsageSettings.showLimits")
            current: group.chat
            resetValue: true
            onEdited: state => group.link.setOption("ai_chatgpt",state)
        }
        SettingToggle {
            objectName: "aiUsagePercent"
            visible: group.chat
            text: Tr.t("aiUsageSettings.show")
            current: group.link.aiUsagePercent
            resetValue: true
            onEdited: state => group.link.send({v: 1, op: "set", key: "ai_usage_percent", value: state})
        }
    }
    SettingsGroup {
        heading: Tr.t("display.openRouter")
        icon: "openrouter"
        SettingToggle {
            objectName: "aiRouter"
            text: Tr.t("aiUsageSettings.showBalance")
            current: group.router
            resetValue: true
            onEdited: state => group.link.setOption("ai_openrouter",state)
        }
        RowLayout {
            visible: group.router
            Field {
                id: keyField
                objectName: "openRouterKey"
                Layout.fillWidth: true
                placeholderText: Tr.t("aiUsageSettings.keyApiOpenrouter")
                Accessible.name: placeholderText
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                enabled: !writer.running
                maximumLength: 1025
                onAccepted: if (save.enabled) save.click()
                onTextChanged: writer.notice = ""
            }
            ActionButton {
                id: save
                text: Tr.t("common.saveKey")
                enabled: keyField.enabled && !!keyField.text.trim()
                onClicked: {
                    if (!/^[!-~]{1,1024}$/.test(keyField.text.trim())) {
                        writer.notice = Tr.t("aiUsageSettings.checkKeyEnterWithout");
                        return;
                    }
                    writer.stdinEnabled = true;
                    writer.running = true;
                }
            }
        }
        PageText {
            visible: group.router
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: writer.notice || Tr.t("aiUsageSettings.keyOpenrouterApiKey")
            color: Tokens.muted
        }
    }
    onRouterChanged: if (!router && keyField) keyField.clear()
    Process {
        id: writer
        property string notice: ""
        command: ["timeout", "60", "secret-tool", "store", "--label=Hoshira · OpenRouter", "service", "hoshira", "account", "openrouter"]
        onStarted: {
            write(keyField.text.trim());
            stdinEnabled = false;
            keyField.clear();
        }
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => {
            notice = code === 0 ? Tr.t("aiUsageSettings.keyRefreshMenu") : Tr.t("aiUsageSettings.failedSaveKeyCheckSecret");
        }
    }
    OpenCodeSettings { link: group.link; assistant: group.assistant; Layout.fillWidth: true }
    AiIntegration { link: group.link }
}
