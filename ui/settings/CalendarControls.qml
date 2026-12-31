pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        heading: Tr.t("common.calendarCaldav")
        icon: "calendar"
        description: Tr.t("calendarControls.onlyPasswordApps")
        Field {
            id: address
            Layout.fillWidth: true
            placeholderText: Tr.t("calendarControls.addressCaldavHttps")
            Accessible.name: Tr.t("calendarControls.addressCaldav")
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
                placeholderText: Tr.t("calendarControls.login")
                Accessible.name: placeholderText
                text: group.service.user
                enabled: group.editable
                onAccepted: password.forceActiveFocus()
            }
            Field {
                id: password
                passwordMaskDelay: 0
                Layout.fillWidth: true
                placeholderText: Tr.t("calendarControls.passwordApps")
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
                text: group.connected ? Tr.t("calendarControls.reconnect") : Tr.t("common.connect")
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
                text: Tr.t("common.refresh")
                onClicked: group.service.refresh()
            }
            ActionButton {
                visible: group.connected
                enabled: group.editable
                text: Tr.t("calendarControls.disableCalendar")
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
            text: group.service.busy ? Tr.t("calendarControls.sync") : group.service.error || (group.connected
                ? Tr.t("calendarControls.eventsPrefix") + group.service.events.length + Tr.t("calendarControls.updated") + group.service.updated + Tr.t("calendarControls.value15Min")
                : group.disconnectRequested ? Tr.t("calendarControls.passwordDeleteHoshira") : "")
            color: group.service.error ? Tokens.warning : Tokens.muted
        }
    }
    SettingsGroup {
        heading: Tr.t("calendarControls.island")
        icon: "bell"
        enabled: group.link.ready && !group.link.needsUpdate
        SettingRange {
            objectName: "meetingReminder"
            title: Tr.t("common.eventReminder")
            minimum: 0; maximum: 60; suffix: Tr.t("common.minutes")
            current: group.link.preferences.island?.meeting_minutes ?? 10
            resetValue: 10
            onEdited: value => group.link.setOption("island", {meeting_minutes: Math.round(value)})
        }
        PageText {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: Tr.t("calendarControls.specify0Disable")
            color: Tokens.muted
        }
    }
}
