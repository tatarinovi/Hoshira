pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    spacing: 16
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: page.link.idleIssue || Tr.t("powerIdle.specifyTimeTimer")
        color: page.link.idleIssue ? Tokens.warning : Tokens.muted
    }
    component Timeout: SettingsGroup {
        id: group
        required property string key
        readonly property int current: page.link.preferences[key] ?? 0
        enabled: page.link.ready && !page.link.needsUpdate
        RowLayout {
            Layout.fillWidth: true
            uniformCellSizes: true
            spacing: 4
            Repeater {
                model: [0, 1, 5, 10, 15, 30, 60]
                ActionButton {
                    required property int modelData
                    objectName: group.key + "-" + modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    leftPadding: 4
                    rightPadding: 4
                    Accessible.name: group.heading + " · " + text
                    text: modelData ? modelData + Tr.t("common.minutes") : Tr.t("common.offShort")
                    selected: group.current === modelData
                    onClicked: {
                        if (!selected) page.link.setOption(group.key, modelData);
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            PageText {
                Layout.fillWidth: true
                text: Tr.t("powerIdle.intervalMin")
                wrapMode: Text.Wrap
            }
            Field {
                id: minutes
                objectName: group.key + "-input"
                Accessible.name: group.heading + Tr.t("powerIdle.minutes")
                Layout.preferredWidth: 84
                maximumLength: 4
                validator: IntValidator { bottom: 0; top: 1440 }
                text: String(group.current)
                onAccepted: if (apply.enabled) apply.click()
            }
            ActionButton {
                id: apply
                text: Tr.t("common.apply")
                enabled: minutes.acceptableInput && /^\d+$/.test(minutes.text) && Number(minutes.text) !== group.current
                onClicked: page.link.setOption(group.key, Number(minutes.text))
            }
            ResetButton {
                field: group.heading
                enabled: group.current > 0
                hint: Tr.t("common.poweroff")
                onClicked: page.link.setOption(group.key, 0)
            }
        }
        PageText {
            visible: !minutes.acceptableInput
            text: Tr.t("powerIdle.value0Until1440Minutes")
            color: Tokens.warning
        }
    }
    Timeout {
        key: "idle_lock_minutes"
        heading: Tr.t("common.autoLock")
        icon: "lock"
        description: Tr.t("powerIdle.loginNeedPasswordVideo")
    }
    Timeout {
        key: "idle_screen_minutes"
        heading: Tr.t("common.blankScreens")
        icon: "monitor"
        description: Tr.t("powerIdle.keepScreenControls")
    }
    Timeout {
        key: "idle_sleep_minutes"
        heading: Tr.t("common.sleep")
        icon: "quiet"
        description: page.link.preferences.idle_lock_minutes
            ? Tr.t("powerIdle.screenTimer")
            : Tr.t("powerIdle.offWithoutLockScreen")
    }
}
