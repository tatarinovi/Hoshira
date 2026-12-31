pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: group
    required property CoreLink link
    readonly property CalendarService service: link.calendar
    readonly property bool connected: !!service.url
    property bool disconnectRequested: false
    onConnectedChanged: if (connected) disconnectRequested = false
    readonly property bool editable: link.ready && !link.needsUpdate && !service.busy
    spacing: 16
    SettingsGroup {
        heading: "Календарь CalDAV"
        icon: "calendar"
        description: "Только чтение. Пароль приложения хранится в системной связке ключей."
        Field {
            id: address
            Layout.fillWidth: true
            placeholderText: "Адрес CalDAV (https://…)"
            Accessible.name: "Адрес CalDAV"
            text: group.service.url
            maximumLength: 2048
            enabled: group.editable
            onAccepted: login.forceActiveFocus()
        }
        RowLayout {
            spacing: 8
            Field {
                id: login
                Layout.fillWidth: true
                placeholderText: "Логин"
                Accessible.name: placeholderText
                text: group.service.user
                enabled: group.editable
                onAccepted: password.forceActiveFocus()
            }
            Field {
                id: password
                passwordMaskDelay: 0
                Layout.fillWidth: true
                placeholderText: "Пароль приложения"
                Accessible.name: placeholderText
                echoMode: TextInput.Password
                enabled: group.editable
                onAccepted: if (connectButton.enabled) connectButton.click()
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            ActionButton {
                id: connectButton
                selected: true
                text: group.connected ? "Переподключить" : "Подключить"
                enabled: group.editable && !!password.text && !!login.text.trim() && !!address.text.trim()
                onClicked: {
                    group.disconnectRequested = false;
                    group.service.sync(address.text.trim(), login.text.trim(), password.text);
                    password.clear();
                }
            }
            ActionButton {
                visible: group.connected
                enabled: group.editable
                text: "Обновить"
                onClicked: group.service.refresh()
            }
            ActionButton {
                visible: group.connected
                enabled: group.editable
                text: "Отключить календарь"
                onClicked: {
                    group.disconnectRequested = true;
                    password.clear();
                    group.link.setOption("calendar", null);
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: !!text
            text: group.service.busy ? "Синхронизация…" : group.service.error || (group.connected
                ? "Событий · " + group.service.events.length + " · Обновлено в " + group.service.updated + " · Каждые 15 мин"
                : group.disconnectRequested ? "Пароль остался в связке ключей. Чтобы удалить его, найдите Hoshira CalDAV в менеджере паролей." : "")
            color: group.service.error ? Tokens.warning : Tokens.muted
        }
    }
    SettingsGroup {
        heading: "Встречи в острове"
        icon: "bell"
        enabled: group.link.ready && !group.link.needsUpdate
        SettingRange {
            objectName: "meetingReminder"
            title: "Напоминание о встрече"
            minimum: 0; maximum: 60; suffix: " мин"
            current: group.link.preferences.island?.meeting_minutes ?? 10
            resetValue: 10
            onEdited: value => group.link.setOption("island", {meeting_minutes: Math.round(value)})
        }
        PageText {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: "Укажите 0, чтобы отключить напоминания"
            color: Tokens.muted
        }
    }
}
