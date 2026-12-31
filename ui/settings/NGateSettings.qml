pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property NGate vpn
    heading: Tr.t("display.cryptoProNgate")
    icon: "shield"
    description: Tr.t("nGateSettings.profileClientNgateMenu")
    RowLayout {
        spacing: 8
        PageText {
            Layout.fillWidth: true
            text: group.vpn.error || group.vpn.detail
            color: group.vpn.error ? Tokens.warning : Tokens.muted
            wrapMode: Text.Wrap
        }
        ActionButton {
            text: Tr.t("nGateSettings.openNgate")
            enabled: group.vpn.available && !group.vpn.busy
            onClicked: group.vpn.openClient()
        }
    }
}
