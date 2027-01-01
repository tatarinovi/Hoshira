// Adapted from Trendorin/yami v4.0.1 shell/src/widgets.rs bt.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../design"
import "../../i18n/Tr.js" as Tr

Item {
    id: card
    property color accent: Tokens.accent
    required property var status
    readonly property bool powered: !!status?.adapter?.enabled
    readonly property var connected: visible && powered
        ? (status.devices?.values ?? []).filter(d => d?.connected) : []
    readonly property string summary: !status?.adapter ? Tr.t("common.noAdapter")
        : !powered ? Tr.t("common.offMasculine")
        : !connected.length ? Tr.t("widgetBluetooth.none")
        : Tr.t("widgetBluetooth.count").arg(connected.length)
    readonly property int textSize: Math.max(11, Math.min(Tokens.body + 4, Math.round(width / 18)))
    readonly property int rowHeight: Math.max(26, textSize + 12)
    readonly property int capacity: Math.max(0, Math.min(4, Math.floor((height - rowHeight - 6) / rowHeight)))
    readonly property bool compact: width < 224

    function glyph(icon: string): string {
        if (icon.includes("keyboard")) return "keyboard";
        if (icon.includes("mouse") || icon.includes("touchpad")) return "mouse";
        if (icon.includes("gaming") || icon.includes("joystick")) return "game";
        if (icon.includes("phone") && !icon.includes("headphone")) return "phone";
        if (icon.includes("audio") || icon.includes("headset") || icon.includes("headphone")) return "sound";
        if (icon.includes("computer") || icon.includes("display")) return "monitor";
        return "bluetooth";
    }

    component Label: Text {
        textFormat: Text.PlainText
        font.family: Tokens.uiFont
        font.pixelSize: card.textSize
        color: Tokens.text
        elide: Text.ElideRight
        Layout.minimumWidth: 0
        Layout.fillWidth: true
    }
    Column {
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        RowLayout {
            width: parent.width
            height: card.rowHeight
            spacing: 8
            Glyph {
                kind: card.powered ? "bluetooth" : "bluetoothOff"
                size: card.textSize + 6
                ink: card.powered ? card.accent : Tokens.muted
            }
            Label { text: Tr.t("display.bluetooth"); font.weight: Font.DemiBold }
            Label {
                visible: !!card.connected.length
                Layout.fillWidth: false
                text: card.compact ? String(card.connected.length) : card.summary
                Accessible.name: card.summary
                font.pixelSize: card.textSize - 1
                color: Tokens.muted
            }
        }
        Item { width: parent.width; height: 6 }
        Label {
            objectName: "btEmpty"
            width: parent.width
            visible: !card.connected.length
            text: card.summary
            color: Tokens.muted
        }
        Repeater {
            model: card.connected.slice(0, card.capacity)
            RowLayout {
                id: row
                required property var modelData
                required property int index
                objectName: "btRow-" + index
                width: card.width
                height: card.rowHeight
                spacing: card.compact ? 5 : 8
                readonly property real level: modelData.batteryAvailable && Number.isFinite(modelData.battery)
                    && modelData.battery >= 0 && modelData.battery <= 1 ? modelData.battery : -1
                readonly property color ink: level <= 0.15 ? Tokens.warning : card.accent
                Glyph {
                    kind: card.glyph(row.modelData.icon ?? "")
                    size: card.textSize + 4
                    ink: card.accent
                }
                Label { text: row.modelData.name || Tr.t("display.bluetooth") }
                Rectangle {
                    visible: row.level >= 0 && !card.compact
                    implicitWidth: 24
                    implicitHeight: 12
                    radius: 3
                    border.width: 1
                    border.color: Tokens.muted
                    color: "transparent"
                    Rectangle {
                        x: 2; y: 2
                        width: (parent.width - 4) * Math.max(0, row.level)
                        height: parent.height - 4
                        radius: 1
                        color: row.ink
                    }
                    Rectangle {
                        x: parent.width + 1
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2; height: 5; radius: 1
                        color: Tokens.muted
                    }
                }
                Label {
                    objectName: "btCharge-" + row.index
                    visible: row.level >= 0
                    text: visible ? Math.round(row.level * 100) + "%" : ""
                    color: row.level <= 0.15 ? Tokens.warning : Tokens.muted
                    font.family: Tokens.numberFont
                    horizontalAlignment: Text.AlignRight
                    Layout.fillWidth: false
                    Layout.preferredWidth: 3 * card.textSize
                }
            }
        }
    }
}
