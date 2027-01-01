pragma ComponentBehavior: Bound
import QtQuick

// Instantiate the selected module only while its popup is on screen.
PanelPopup {
    id: popup
    required property Component page
    property real preferredWidth: 380
    property real preferredHeight: 390
    readonly property var view: body.item
    width: Math.min(parent.Screen.width - 16, preferredWidth + leftPadding + rightPadding)
    height: Math.min(parent.Screen.height - 112, preferredHeight + topPadding + bottomPadding)
    contentItem: Loader {
        id: body
        active: popup.visible
        sourceComponent: popup.page
    }
}
