pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property Throne throne
    required property CoreLink link
    heading: "Rawline"
    icon: "shield"
    description: "Локальный API · 127.0.0.1:9095. При подключении Hoshira включает TUN и запускает последний профиль или предлагает выбрать его."
    Component.onCompleted: throne.inspect()
    RowLayout {
        visible: group.throne.installed
        Layout.fillWidth: true
        PageText { Layout.fillWidth: true; text: "Фоновый процесс" }
        QuickSwitch {
            objectName: "rawlineBackground"
            text: "Фоновый процесс Rawline"
            checkedState: group.throne.background
            enabled: !group.throne.busy && !writer.running && !(checkedState && group.throne.available && group.throne.active)
            onClicked: group.throne.changeUnit(checkedState ? "stop" : "start")
        }
    }
    RowLayout {
        visible: group.throne.installed
        Layout.fillWidth: true
        PageText { Layout.fillWidth: true; text: "Запускать при входе в систему" }
        QuickSwitch {
            objectName: "rawlineAutostart"
            text: "Автозапуск Rawline"
            enabled: !group.throne.busy && !writer.running
            checkedState: group.throne.autostart
            onClicked: group.throne.changeUnit(checkedState ? "disable" : "enable")
        }
    }
    PageText {
        visible: group.throne.installed
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: group.throne.background && group.throne.available && group.throne.active
            ? "Перед остановкой фонового процесса отключите VPN."
            : "Для открытия окна Rawline остановите фоновый процесс. Автозапуск действует со следующего входа."
        color: Tokens.muted
    }
    Field {
        id: keyField
        objectName: "rawlineKey"
        Layout.fillWidth: true
        placeholderText: group.throne.needsKey ? "Ключ API Rawline" : "Введите новый ключ для замены"
        echoMode: TextInput.Password
        passwordMaskDelay: 0
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        enabled: !writer.running && !group.link.needsUpdate
        onAccepted: if (save.enabled) save.click()
        onTextChanged: writer.issue = ""
    }
    RowLayout {
        Layout.fillWidth: true
        ActionButton {
            id: save
            objectName: "rawlineSave"
            text: "Сохранить ключ"
            enabled: keyField.enabled && !group.throne.busy && !!keyField.text.trim()
            onClicked: {
                if (!/^[A-Za-z0-9_-]{43}$/.test(keyField.text.trim())) {
                    writer.issue = "Вставьте только ключ из 43 символов без RAWLINE_KEY=";
                    return;
                }
                writer.running = true;
            }
        }
        ActionButton {
            text: "Проверить связь"
            enabled: !group.throne.busy && !writer.running
            onClicked: group.throne.inspect()
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: writer.issue || group.throne.unitError || group.throne.error || (group.throne.busy ? "Проверяем подключение…"
            : group.throne.available ? "API доступен · VPN " + (group.throne.active ? "включён" : "выключен")
                + " · TUN " + (group.throne.tunEnabled ? "включён" : "выключен") : group.throne.installed && !group.throne.background ? "Фоновый процесс остановлен" : "")
        color: writer.issue || group.throne.unitError || group.throne.error ? Tokens.warning : Tokens.muted
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Ключ хранится в отдельном файле с доступом только для вашего пользователя. Если копировали ключ, удалите его из истории буфера обмена."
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
            if (code !== 0) issue = "Не удалось сохранить ключ Rawline";
            else group.throne.refresh();
        }
    }
}
