pragma ComponentBehavior: Bound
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
        heading: "Лимиты ИИ на панели"
        icon: "panels"
        SettingToggle {
            objectName: "aiUsageEnabled"
            text: "Показывать модуль на панели"
            current: group.master
            resetValue: true
            onEdited: state => group.link.setOption("ai_usage_enabled",state)
        }
        PageText {
            visible: group.master && !group.chat && !group.router
            text: "Включите ChatGPT или OpenRouter, чтобы показать значок"
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        SettingChoices {
            objectName: "aiUsageInterval"
            title: "Частота обновления"
            current: group.link.aiUsageMinutes
            initial: 5
            options: [[1,"1 мин"],[5,"5 мин"],[15,"15 мин"],[30,"30 мин"],[60,"1 час"],[0,"Вручную"]]
            onChosen: value => group.link.send({v: 1, op: "set", key: "ai_usage_minutes", value})
        }
    }
    SettingsGroup {
        heading: "ChatGPT"
        icon: "code"
        SettingToggle {
            objectName: "aiChat"
            text: "Показывать лимиты"
            current: group.chat
            resetValue: true
            onEdited: state => group.link.setOption("ai_chatgpt",state)
        }
        SettingToggle {
            objectName: "aiUsagePercent"
            visible: group.chat
            text: "Показывать процент рядом со значком"
            current: group.link.aiUsagePercent
            resetValue: true
            onEdited: state => group.link.send({v: 1, op: "set", key: "ai_usage_percent", value: state})
        }
    }
    SettingsGroup {
        heading: "OpenRouter"
        icon: "openrouter"
        SettingToggle {
            objectName: "aiRouter"
            text: "Показывать баланс и расходы"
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
                placeholderText: "Ключ API OpenRouter"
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
                text: "Сохранить ключ"
                enabled: keyField.enabled && !!keyField.text.trim()
                onClicked: {
                    if (!/^[!-~]{1,1024}$/.test(keyField.text.trim())) {
                        writer.notice = "Проверьте ключ. Введите его без пробелов и переноса строк.";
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
            text: writer.notice || "Ключ хранится в связке паролей. OPENROUTER_API_KEY имеет приоритет."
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
            notice = code === 0 ? "Ключ сохранён. Нажмите «Обновить» в меню лимитов." : "Не удалось сохранить ключ. Проверьте secret-tool и разблокируйте хранилище паролей.";
        }
    }
    OpenCodeSettings { link: group.link; assistant: group.assistant; Layout.fillWidth: true }
    AiIntegration { link: group.link }
}
