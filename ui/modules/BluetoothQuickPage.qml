pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var service
    required property bool scanning
    readonly property bool powered: service.adapter?.enabled ?? false
    readonly property var devices: visible && powered ? service.devices?.values ?? [] : []
    signal scanRequested()
    spacing: 8

    component Label: Text {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        textFormat: Text.PlainText
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
        color: Tokens.text
        elide: Text.ElideRight
    }
    QuickCard {
        hovered: radio.hovered
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 9
            ActionButton {
                id: radio
                Layout.fillWidth: true
                enabled: !!page.service.adapter
                text: Tr.t("display.bluetooth")
                leftPadding: 0
                rightPadding: 0
                background: Rectangle { radius: Tokens.radius; color: radio.visualFocus ? Tokens.hover : "transparent" }
                onClicked: page.service.toggleBluetooth()
                contentItem: RowLayout {
                    spacing: 10
                    Glyph { kind: "bluetooth"; size: 20; ink: page.powered ? Tokens.accent : Tokens.muted }
                    Label { text: radio.text; font.weight: Font.Medium }
                    Label {
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Tokens.caption
                        color: Tokens.muted
                        text: !radio.enabled ? Tr.t("common.noAdapter") : page.powered ? Tr.t("common.enabledMasculine") : Tr.t("common.offMasculine")
                    }
                }
            }
            QuickSwitch {
                objectName: "bluetoothToggle"
                enabled: radio.enabled
                text: radio.text
                checkedState: page.powered
                onClicked: page.service.toggleBluetooth()
            }
        }
    }
    Repeater {
        model: 2
        QuickCard {
            id: section
            required property int index
            readonly property var items: page.devices.filter(d => d.connected === (index === 0))
            visible: items.length > 0
            implicitHeight: rows.implicitHeight + 12
            ColumnLayout {
                id: rows
                x: 6
                y: 6
                width: parent.width - 12
                spacing: 0
                Label {
                    Layout.margins: 8
                    text: section.index === 0 ? Tr.t("bluetoothQuickPage.connectedDevices") : Tr.t("bluetoothQuickPage.availableDevices")
                    color: Tokens.muted
                    font.pixelSize: Tokens.caption
                }
                Repeater {
                    model: section.items
                    ActionButton {
                        id: device
                        required property var modelData
                        readonly property string actionName: modelData.pairing ? Tr.t("common.cancelAction") : !modelData.paired ? Tr.t("bluetoothQuickPage.pairing") : modelData.connected ? Tr.t("common.disable") : Tr.t("common.connect")
                        text: modelData.name + " · " + actionName
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        implicitHeight: 36 + Tokens.delta
                        onClicked: page.service.connectDevice(modelData)
                        background: Rectangle {
                            radius: Tokens.radius
                            color: device.hovered || device.visualFocus ? Tokens.hover : "transparent"
                        }
                        contentItem: RowLayout {
                            spacing: 10
                            Glyph { kind: device.modelData.connected ? "check" : "bluetooth"; size: 18; ink: device.modelData.connected ? Tokens.accent : Tokens.muted }
                            Label { id: nameLabel; text: device.modelData.name }
                            Label {
                                Layout.fillWidth: false
                                text: device.actionName
                                color: device.hovered ? Tokens.accent : Tokens.muted
                                font.pixelSize: Tokens.caption
                            }
                        }
                        Hint { showing: device.hovered && nameLabel.truncated; text: device.text }
                    }
                }
            }
        }
    }
    QuickCard {
        visible: page.powered
        hovered: scan.hovered
        ActionButton {
            id: scan
            objectName: "bluetoothScan"
            anchors.fill: parent
            leadingGlyph: "search"
            text: page.scanning ? Tr.t("bluetoothQuickPage.stopSearch") : Tr.t("bluetoothQuickPage.findDevices")
            background: Rectangle { radius: Tokens.radius; color: scan.visualFocus || page.scanning ? Tokens.panelSelection : "transparent" }
            onClicked: page.scanRequested()
        }
    }
}
