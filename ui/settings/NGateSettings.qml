pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property NGate vpn
    heading: "CryptoPro NGate"
    icon: "shield"
    description: "Профиль и вход настраиваются в официальном клиенте. Переключатель в меню сети использует команды его трея."
    RowLayout {
        PageText {
            Layout.fillWidth: true
            text: group.vpn.error || group.vpn.detail
            color: group.vpn.error ? Tokens.warning : Tokens.muted
            wrapMode: Text.Wrap
        }
        ActionButton {
            text: "Открыть NGate"
            enabled: group.vpn.available && !group.vpn.busy
            onClicked: group.vpn.openClient()
        }
    }
}
