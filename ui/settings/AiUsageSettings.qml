pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property CoreLink link
    heading: "Лимиты ИИ"
    icon: "ai_usage"
    SettingChoices {
        objectName: "aiUsageInterval"
        title: "Частота обновления"
        current: group.link.aiUsageMinutes
        initial: 5
        options: [[1,"1 мин"],[5,"5 мин"],[15,"15 мин"],[30,"30 мин"],[60,"1 час"],[0,"Вручную"]]
        onChosen: value => group.link.send({v: 1, op: "set", key: "ai_usage_minutes", value})
    }
    RowLayout {
        PageText { Layout.fillWidth: true; text: "Остаток лимита ChatGPT рядом со значком" }
        ResetButton {
            field: "Процент ChatGPT"
            hint: "Показывать"
            enabled: !group.link.aiUsagePercent
            onClicked: group.link.send({v: 1, op: "set", key: "ai_usage_percent", value: true})
        }
        QuickSwitch {
            objectName: "aiUsagePercent"
            text: "Процент ChatGPT"
            checkedState: group.link.aiUsagePercent
            enabled: !group.link.needsUpdate
            onClicked: group.link.send({v: 1, op: "set", key: "ai_usage_percent", value: !checkedState})
        }
    }
    RowLayout {
        Field {
            id: keyField
            objectName: "openRouterKey"
            Layout.fillWidth: true
            placeholderText: "Ключ API OpenRouter"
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
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: writer.notice || "Ключ сохраняется в системном хранилище паролей. Переменная OPENROUTER_API_KEY имеет приоритет."
        color: Tokens.muted
    }
    Process {
        id: writer
        property string notice: ""
        command: ["timeout", "60", "secret-tool", "store", "--label=Sorae · OpenRouter", "service", "sorae", "account", "openrouter"]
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
}
