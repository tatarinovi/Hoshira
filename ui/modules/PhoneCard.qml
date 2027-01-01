pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../i18n/Tr.js" as Tr

Rectangle {
    id: card
    required property var phone
    required property var device
    required property bool anonymous
    signal openSettings()
    readonly property bool online: device.online && device.paired
    readonly property bool canAct: online && phone.restricted
    readonly property string title: anonymous || !device.name ? Tr.t("phone.page") : device.name
    readonly property string status: !online ? Tr.t("phone.offline")
        : Tr.t("phone.online") + (device.charge != null ? " · " + device.charge + " %" : "")
    implicitHeight: Math.max(Tokens.expressive ? 62 : 52, labels.implicitHeight + 14)
    radius: Tokens.expressive ? Tokens.corner(20) : Tokens.radius
    color: Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.text, .09)
    RowLayout {
        anchors.fill: parent
        anchors.rightMargin: 8
        spacing: 4
        ActionButton {
            objectName: "phoneDetails"
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            Accessible.name: card.title + " · " + card.status
            onClicked: card.openSettings()
            contentItem: RowLayout {
                spacing: 10
                Glyph { kind: "phone"; ink: card.online ? Tokens.accent : Tokens.muted }
                ColumnLayout {
                    id: labels
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: card.title
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: Tokens.uiFont
                        font.pixelSize: Tokens.label
                        font.weight: Font.Medium
                        color: Tokens.text
                    }
                    Text {
                        Layout.fillWidth: true
                        text: card.phone.failed ? Tr.t("phone.failed") : card.status
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.family: Tokens.uiFont
                        font.pixelSize: Tokens.caption
                        color: card.phone.failed ? Tokens.warning : Tokens.muted
                    }
                }
                Glyph { kind: "next"; size: 15; ink: Tokens.muted }
            }
        }
        PanelIcon {
            objectName: "phonePing"
            visible: card.canAct
            enabled: !card.phone.busy
            glyph: "send"
            text: Tr.t("phone.ping")
            onClicked: card.phone.act("poke", {dev:card.device.id})
        }
        PanelIcon {
            objectName: "phoneRing"
            visible: card.canAct && card.device.can.includes("ring")
            enabled: !card.phone.busy
            glyph: "bell"
            text: Tr.t("phone.ring")
            onClicked: card.phone.act("ring", {dev:card.device.id})
        }
    }
}
