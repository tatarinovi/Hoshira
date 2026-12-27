pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property CoreLink link
    readonly property CalendarService service: link.calendar
    readonly property bool connected: !!service.url
    readonly property bool editable: link.ready && !link.needsUpdate && !service.busy
    heading: "Календарь"
    icon: "clock"
    description: "CalDAV · только чтение. Пароль приложения сохраняется в системной связке ключей."
    Field {
        id: address
        Layout.fillWidth: true
        placeholderText: "https://…  Адрес CalDAV"
        Accessible.name: "Адрес CalDAV"
        text: group.service.url
        maximumLength: 2048
        enabled: group.editable
        onAccepted: login.forceActiveFocus()
    }
    RowLayout {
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
            Layout.fillWidth: true
            placeholderText: "Пароль приложения"
            Accessible.name: placeholderText
            echoMode: TextInput.Password
            enabled: group.editable
            onAccepted: if (connectButton.enabled) connectButton.click()
        }
    }
    RowLayout {
        ActionButton {
            id: connectButton
            selected: true
            text: group.connected ? "Переподключить" : "Подключить"
            enabled: group.editable && !!password.text && !!login.text.trim() && !!address.text.trim()
            onClicked: {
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
            text: "Отключить"
            onClicked: {
                password.clear();
                group.link.setOption("calendar", null);
            }
        }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        visible: !!text
        text: group.service.busy ? "Синхронизация…" : group.service.error || (group.connected ? "Событий · " + group.service.events.length + "    Обновлено в " + group.service.updated + "    Интервал · 15 минут" : "")
        color: group.service.error ? Tokens.warning : Tokens.muted
    }
}
