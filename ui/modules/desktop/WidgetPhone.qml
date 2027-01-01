// Adapted from Trendorin/yami 4.0.1 shell/src/phone.rs widget, art and signal.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../services"
import "../../settings/Navigation.js" as Nav
import "../../i18n/Tr.js" as Tr

Item {
    id: card
    property color accent: Tokens.accent
    objectName: "desktopPhone"
    required property var link
    required property string output
    readonly property PhoneLink service: link.phone
    PhoneClient { phone: card.service }
    readonly property var device: service.devices.find(d => d.paired && d.online) ?? service.devices.find(d => d.paired)
    readonly property bool connected: !!device?.online
    readonly property bool actions: connected && service.restricted && height >= 92
    readonly property int charge: connected ? device.charge ?? -1 : -1
    readonly property color ink: charge >= 0 && charge <= 15 && !device?.charging ? Tokens.warning : card.accent
    readonly property string title: !device || link.privateOn(output) ? Tr.t("phone.page") : device.name || Tr.t("phone.page")
    readonly property string detail: !service.online ? Tr.t("widgetPhone.off")
        : !device ? Tr.t("widgetPhone.pair") : !connected ? Tr.t("phone.offline")
        : service.failed ? Tr.t("phone.failed") : charge < 0 ? Tr.t("phone.online")
        : charge + " %" + (device.charging ? Tr.t("widgetPhone.charging") : "")
    ActionButton {
        id: details
        z: 1
        anchors.fill: parent
        anchors.bottomMargin: card.actions ? Math.max(0, card.height - controls.y - column.y) : 0
        background: Rectangle {
            color: "transparent"
            border.width: details.visualFocus ? 1 : 0
            border.color: card.accent
            radius: Tokens.radius
        }
        contentItem: Item {}
        Accessible.name: card.title + " · " + card.detail
        onClicked: card.service.online ? card.link.openSettingField(Nav.phone,"",-1) : card.link.openNetworkSettings()
    }
    // Only action buttons own input above the full-card settings shortcut.
    Rectangle {
        id: handset
        width: Math.min(49,card.width * .19,card.height * .44)
        height: width * 1.94
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        radius: width * .23
        color: "transparent"
        border.width: 2
        border.color: card.connected ? card.ink : Tokens.muted
        Column {
            anchors.fill: parent
            anchors.margins: 5
            spacing: 2
            Repeater {
                model: 10
                Rectangle {
                    required property int index
                    width: parent.width
                    height: Math.max(1,(parent.height-18)/10)
                    radius: 2
                    color: Qt.alpha(card.ink,card.charge > (9-index)*10 ? .85 : .12)
                }
            }
        }
    }
    ColumnLayout {
        id: column
        anchors.left: handset.right
        anchors.leftMargin: Math.min(16,card.width*.06)
        anchors.right: parent.right
        anchors.rightMargin: 5
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        Text {
            Layout.fillWidth: true
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.subtitle
            font.weight: Font.DemiBold
            text: card.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Tokens.text
        }
        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: card.detail
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.label
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: card.connected ? card.ink : Tokens.muted
            }
            Row {
                visible: card.connected && card.device.signal != null && card.width >= 230
                spacing: 3
                Layout.preferredHeight: 16
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.bottom: parent.bottom
                        width: 4
                        height: 4+4*index
                        radius: 1
                        color: Qt.alpha(card.ink,index < (card.device?.signal ?? 0) ? 1 : .22)
                    }
                }
            }
        }
        RowLayout {
            id: controls
            visible: card.actions
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: ["poke","ring"]
                ActionButton {
                    required property string modelData
                    id: action
                    readonly property bool ring: modelData === "ring"
                    objectName: "widgetPhone-" + modelData
                    visible: !ring || !!card.device?.can.includes("ring")
                    enabled: !card.service.busy && card.actions
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 32
                    Accessible.name: ring ? Tr.t("phone.ring") : Tr.t("phone.ping")
                    contentItem: Item {
                        Glyph { anchors.centerIn: parent; kind: action.ring ? "bell" : "send"; size: 17 }
                    }
                    onClicked: card.service.act(modelData,{dev:card.device.id})
                }
            }
        }
    }
}
