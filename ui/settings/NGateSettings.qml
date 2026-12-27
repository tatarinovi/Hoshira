pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property NGate vpn
    heading: "CryptoPro NGate"
    icon: "shield"
    description: "Для подключения из меню сети сохраните данные входа. Подтвердите вход на телефоне после включения VPN."
    property string message: ""
    property bool failed: false
    readonly property bool editable: !writer.running && !vpn.running
    Component.onCompleted: vpn.refresh()
    Field {
        id: address
        objectName: "ngateAddress"
        Layout.fillWidth: true
        enabled: group.editable
        placeholderText: "Адрес шлюза · https://vpn.example.org"
        Accessible.name: "Адрес шлюза NGate"
        text: group.vpn.url
        onTextEdited: group.message = ""
    }
    Field {
        id: username
        objectName: "ngateLogin"
        Layout.fillWidth: true
        enabled: group.editable
        placeholderText: "Логин"
        Accessible.name: "Логин NGate"
        text: group.vpn.login
        onTextEdited: group.message = ""
    }
    Field {
        id: password
        objectName: "ngatePassword"
        Layout.fillWidth: true
        enabled: group.editable
        placeholderText: group.vpn.login ? "Пароль сохранён · введите новый для замены" : "Пароль"
        Accessible.name: "Пароль NGate"
        echoMode: TextInput.Password
        passwordMaskDelay: 0
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        onAccepted: if (save.enabled) save.click()
        onTextEdited: group.message = ""
    }
    RowLayout {
        ActionButton {
            id: save
            objectName: "ngateSave"
            text: writer.running ? "Сохранение…" : "Сохранить"
            enabled: group.editable && group.vpn.available && !group.vpn.busy && !!address.text.trim() && !!username.text.trim() && !!password.text
            onClicked: writer.running = true
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: group.message || group.vpn.error || (group.vpn.running ? "Перед изменением профиля отключите NGate"
                : !group.vpn.available ? "Требуется NGate Console" : "Пароль хранится в системном кошельке")
            color: group.failed && !!group.message || !!group.vpn.error ? Tokens.warning : Tokens.muted
        }
    }
    Process {
        id: writer
        command: [group.vpn.executable, "ngate", "save"]
        stdinEnabled: true
        onStarted: {
            write(JSON.stringify({url:address.text,login:username.text,password:password.text}) + "\n");
            password.clear();
        }
        stdout: StdioCollector { id: result }
        stderr: StdioCollector {}
        onExited: code => {
            let data;
            try { data = JSON.parse(result.text); } catch (_) { data = null; }
            group.failed = code !== 0 || !data?.ok;
            group.message = group.failed ? data?.error?.message || "Не удалось сохранить профиль" : "Профиль сохранён";
            if (!group.failed) {
                group.vpn.error = "";
                group.vpn.accept(data);
            }
        }
    }
}
