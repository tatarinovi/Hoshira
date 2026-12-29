pragma ComponentBehavior: Bound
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
        text: page.link.idleIssue || "Укажите время без клавиатуры и мыши для каждого действия. Ноль отключает таймер. Проверьте, что бездействием не управляет ещё одна служба."
        color: page.link.idleIssue ? Tokens.warning : Tokens.muted
    }
    component Timeout: SettingsGroup {
        id: group
        required property string key
        readonly property int current: page.link.preferences[key] ?? 0
        enabled: page.link.ready && !page.link.needsUpdate
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [0, 1, 5, 10, 15, 30, 60]
                ActionButton {
                    required property int modelData
                    objectName: group.key + "-" + modelData
                    text: modelData ? modelData + " мин" : "Выкл."
                    selected: group.current === modelData
                    onClicked: {
                        if (!selected) page.link.setOption(group.key, modelData);
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            PageText {
                Layout.fillWidth: true
                text: "Свой интервал, мин"
                wrapMode: Text.Wrap
            }
            Field {
                id: minutes
                objectName: group.key + "-input"
                Accessible.name: group.heading + ", минут"
                Layout.preferredWidth: 84
                maximumLength: 4
                validator: IntValidator { bottom: 0; top: 1440 }
                text: String(group.current)
                onAccepted: if (apply.enabled) apply.click()
            }
            ActionButton {
                id: apply
                text: "Применить"
                enabled: minutes.acceptableInput && /^\d+$/.test(minutes.text) && Number(minutes.text) !== group.current
                onClicked: page.link.setOption(group.key, Number(minutes.text))
            }
            ResetButton {
                field: group.heading
                enabled: group.current > 0
                hint: "Выключить"
                onClicked: page.link.setOption(group.key, 0)
            }
        }
        PageText {
            visible: !minutes.acceptableInput
            text: "Укажите от 0 до 1440 минут."
            color: Tokens.warning
        }
    }
    Timeout {
        key: "idle_lock_minutes"
        heading: "Автоблокировка"
        icon: "lock"
        description: "Для возврата потребуется пароль. Таймер «Не засыпать» и воспроизведение видео не откладывают блокировку."
    }
    Timeout {
        key: "idle_screen_minutes"
        heading: "Гашение экранов"
        icon: "monitor"
        description: "Отключить экраны до следующего ввода. В разделе «Питание» центра управления можно временно оставить экран включённым."
    }
    Timeout {
        key: "idle_sleep_minutes"
        heading: "Сон"
        icon: "quiet"
        description: page.link.preferences.idle_lock_minutes
            ? "Перед автоматическим сном Hoshira дождётся блокировки, даже если её интервал дольше. Отложить сон можно в центре управления."
            : "Автоблокировка выключена. Этот таймер не запросит блокировку перед сном."
    }
}
