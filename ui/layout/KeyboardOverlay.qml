pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../design"
import "../services"

PanelWindow { // qmllint disable uncreatable-type
    id: overlay
    required property StatusService service
    required property string displayName
    property string previous: ""
    property string layout: ""
    property string output: ""
    screen: Quickshell.screens.find(s => s.name === output) ?? Quickshell.screens[0] ?? null
    visible: !!output
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sorae-keyboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    color: "transparent"
    // Give antialiased corners room at fractional output scales. The OSD
    // uses a single tint, avoiding a second hard-edged Wayland blur mask.
    implicitWidth: Math.max(146, Math.min(300, name.implicitWidth + 46)) + 12
    implicitHeight: 128
    Component.onCompleted: previous = service.keyboard
    Connections {
        target: overlay.service
        function onKeyboardChanged() {
            const next = overlay.service.keyboard;
            if (next && overlay.previous && next !== overlay.previous) {
                finish.stop();
                overlay.layout = next;
                overlay.output = overlay.displayName;
                lifetime.restart();
            }
            overlay.previous = next;
        }
    }
    Timer { id: lifetime; interval: 950; onTriggered: finish.restart() }
    Timer { id: finish; interval: Tokens.keyboardFade; onTriggered: overlay.output = "" }
    Rectangle {
        id: bubble
        anchors.fill: parent
        anchors.margins: 6
        radius: 26
        antialiasing: true
        color: Qt.alpha(Tokens.tint, 0.90)
        scale: Tokens.reducedMotion ? 1 : 0.93 + 0.07 * opacity
        opacity: lifetime.running ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: lifetime.running ? Tokens.keyboardReveal : Tokens.keyboardFade
                easing.type: lifetime.running ? Easing.OutCubic : Easing.InQuad
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 13
            color: Tokens.text
            text: overlay.service.layoutLabel(overlay.layout)
            textFormat: Text.PlainText
            font.family: Tokens.headingFont
            font.pixelSize: 46
            font.weight: Font.DemiBold
        }
        Text {
            id: name
            anchors.horizontalCenter: parent.horizontalCenter
            y: 76
            width: parent.width - 24
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            text: ({"Russian":"Русский", "English (US)":"English (US)", "German":"Deutsch", "French":"Français", "Ukrainian":"Українська"})[overlay.layout] ?? overlay.layout
            textFormat: Text.PlainText
            color: Tokens.muted
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.body
        }
    }
}
