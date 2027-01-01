pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../i18n/Tr.js" as Tr
import "../services"
import "../design"

ColumnLayout {
    id: page
    required property CoreLink link
    spacing: 16
    readonly property PhoneLink phone: link.phone
    PhoneClient { phone: page.phone }
    SettingsGroup {
        heading: Tr.t("phone.title")
        icon: "phone"
        description: !page.phone.online ? Tr.t("phone.off") : page.phone.restricted ? Tr.t("phone.safe") : Tr.t("phone.readOnly")
        ActionButton {
            visible: !page.phone.online
            text: Tr.t("common.refresh")
            onClicked: page.phone.attach()
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            visible: page.phone.restricted
            enabled: !page.phone.busy
            ActionButton {
                objectName: "phoneDiscover"
                text: Tr.t("phone.discover")
                onClicked: page.phone.act("announce", {})
            }
            Field {
                id: addr
                width: 230
                maximumLength: 45
                placeholderText: Tr.t("phone.address")
                Accessible.name: placeholderText
                onAccepted: if (connect.enabled) connect.click()
            }
            ActionButton {
                id: connect
                text: Tr.t("common.connect")
                enabled: !!addr.text.trim()
                onClicked: page.phone.act("connect", {addr:addr.text.trim()})
            }
        }
        PageText {
            visible: page.phone.online && (page.phone.failed || !page.phone.devices.length)
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: page.phone.failed ? Tokens.warning : Tokens.muted
            text: page.phone.failed ? Tr.t("phone.failed") : Tr.t("phone.empty")
        }
    }
    Repeater {
        model: page.phone.devices
        delegate: SettingsGroup {
            id: card
            required property var modelData
            readonly property var device: modelData
            property bool asking: false
            readonly property bool trusted: device.paired && device.online
            heading: device.name || device.id
            icon: "phone"
            description: [device.online ? Tr.t("phone.online") : Tr.t("phone.offline"),
                device.paired ? Tr.t("phone.paired") : Tr.t("phone.unknown"),
                device.charge !== null ? device.charge + " %" : ""].filter(Boolean).join(" · ")
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                visible: card.device.online && card.device.can.length > 0
                text: Tr.t("phone.supports") + " " + card.device.can.map(key =>
                    ({ring:Tr.t("phone.ring"), clip:Tr.t("phone.clip"), browse:Tr.t("phone.browse"),
                      share:Tr.t("phone.share"), media:Tr.t("phone.media")})[key]).join(", ")
            }
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                visible: !!card.device.code
                text: Tr.t("phone.compare") + "  " + card.device.code
                heading: true
            }
            Flow {
                Layout.fillWidth: true
                visible: page.phone.restricted && (!!card.device.code || card.device.paired)
                enabled: !page.phone.busy
                spacing: 8
                ActionButton {
                    objectName: "phoneConfirm"
                    visible: !!card.device.code
                    text: Tr.t("phone.match")
                    onClicked: page.phone.act("hoshira-confirm", {dev:card.device.id, code:card.device.code})
                }
                ActionButton {
                    visible: !!card.device.code
                    text: Tr.t("phone.reject")
                    onClicked: page.phone.act("reject",{dev:card.device.id})
                }
                ActionButton {
                    visible: card.trusted
                    text: Tr.t("phone.ping")
                    onClicked: page.phone.act("poke",{dev:card.device.id})
                }
                ActionButton {
                    visible: card.trusted && card.device.can.includes("ring")
                    text: Tr.t("phone.ring")
                    onClicked: page.phone.act("ring",{dev:card.device.id})
                }
                ActionButton {
                    visible: card.device.paired
                    text: card.asking ? Tr.t("phone.forgetConfirm") : Tr.t("phone.forget")
                    onClicked: {
                        if (card.asking) page.phone.act("unpair",{dev:card.device.id});
                        card.asking = !card.asking;
                    }
                }
                ActionButton {
                    visible: card.asking
                    text: Tr.t("common.cancel")
                    onClicked: card.asking = false
                }
            }
        }
    }
}
