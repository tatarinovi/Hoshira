pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    id: cards
    required property PhoneLink phoneLink
    required property bool anonymous
    signal openSettings()
    spacing: 6
    readonly property int count: rows.count
    PhoneClient { phone: cards.phoneLink }
    Repeater {
        id: rows
        model: cards.phoneLink.devices.filter(device => device.paired)
        PhoneCard {
            required property var modelData
            Layout.fillWidth: true
            phone: cards.phoneLink
            device: modelData
            anonymous: cards.anonymous
            onOpenSettings: cards.openSettings()
        }
    }
}
