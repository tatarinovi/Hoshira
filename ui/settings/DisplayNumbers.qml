pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"
import "../layout"

Scope {
    id: numbers
    required property var connectors
    function identify(): void { hide.restart(); }
    Timer { id: hide; interval: 2600 }
    Variants {
        model: hide.running ? Quickshell.screens.filter(s => numbers.connectors.includes(s.name)) : []
        GlassWindow {
            id: badge
            required property var modelData
            screen: modelData
            implicitWidth: 178
            implicitHeight: 140
            WlrLayershell.layer: WlrLayer.Overlay
            normalNamespace: "hoshira-display-id"
            requestedVisible: true
            liquidRegion: Region { width: 178; height: 140; radius: Tokens.corner(26) }
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            color: "transparent"
            Rectangle {
                anchors.fill: parent
                radius: Tokens.corner(26)
                color: Tokens.liquidGlass ? "transparent" : Tokens.expressive ? Tokens.surfaceHigh : Qt.alpha(Tokens.tint, 0.94)
                Column {
                    anchors.centerIn: parent
                    PageText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        font.family: Tokens.numberFont
                        font.pixelSize: 64
                        font.weight: Font.DemiBold
                        color: Tokens.accent
                        text: numbers.connectors.indexOf(badge.modelData?.name) + 1
                    }
                    PageText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: badge.modelData?.name ?? ""
                        font.pixelSize: Tokens.subtitle
                        color: Tokens.text
                    }
                }
            }
        }
    }
}
