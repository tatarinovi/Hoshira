pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    id: cards
    required property string executable
    required property bool anonymous
    signal openSettings()
    spacing: 6
    readonly property int count: rows.count
    PhoneLink { id: phoneLink; executable: cards.executable }
    Repeater {
        id: rows
        model: phoneLink.devices.filter(device => device.paired)
        PhoneCard {
            required property var modelData
            Layout.fillWidth: true
            phone: phoneLink
            device: modelData
            anonymous: cards.anonymous
            onOpenSettings: cards.openSettings()
        }
    }
}
