// Leave inline components unbound so SettingToggle can instantiate Track.
import QtQuick

ActionButton {
    id: toggle
    required property bool checkedState
    implicitWidth: Tokens.expressive ? 60 : 44
    implicitHeight: Tokens.expressive ? 40 : 36
    padding: 0
    Accessible.role: Accessible.CheckBox
    Accessible.checked: toggle.checkedState
    contentItem: Item {}
    background: Rectangle {
        color: "transparent"
        radius: Tokens.expressive ? Tokens.corner(20) : Tokens.radius
        border.color: Tokens.accent
        border.width: toggle.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
        Track {
            anchors.centerIn: parent
            checked: toggle.checkedState
            pressed: toggle.down
            hovered: toggle.hovered
        }
    }

    // Settings rows own the click target and focus. Share only the visual track.
    component Track: Rectangle {
        id: track
        required property bool checked
        required property bool pressed
        required property bool hovered
        property bool settingsRow: false
        implicitWidth: Tokens.expressive ? 52 : settingsRow ? 42 : 36
        implicitHeight: Tokens.expressive ? 32 : settingsRow ? 24 : 21
        radius: Tokens.expressive ? Tokens.corner(16) : settingsRow ? Tokens.radius : Tokens.corner(11)
        border.width: Tokens.expressive && !checked ? 2 : 0
        border.color: Tokens.outline
        color: checked ? Tokens.accent : Tokens.expressive ? Tokens.surfaceHighest
            : settingsRow ? Tokens.track : Qt.alpha(Tokens.text, hovered ? 0.3 : 0.18)
        Behavior on color { ColorAnimation { duration: Tokens.expressive ? Tokens.effectFast : Tokens.fade } }
        Rectangle {
            property real centerX: track.checked ? track.width - track.height / 2 : track.height / 2
            x: centerX - width / 2
            y: (track.height - height) / 2
            width: Tokens.expressive ? (track.pressed ? 28 : track.checked ? 24 : 16) : track.settingsRow ? 18 : 15
            height: width
            radius: width / 2
            color: track.checked ? Tokens.accentInk : Tokens.expressive ? Tokens.outline : Tokens.text
            Behavior on width {
                enabled: Tokens.expressive && !Tokens.reducedMotion
                SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.1 }
            }
            Behavior on centerX {
                NumberAnimation {
                    duration: Tokens.expressive ? Tokens.effectDefault : Tokens.fade
                    easing.type: Tokens.expressive ? Easing.BezierSpline : track.settingsRow ? Easing.Linear : Easing.OutCubic
                    easing.bezierCurve: Tokens.spatialFastCurve
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 40
                height: width
                radius: width / 2
                visible: Tokens.expressive && opacity > 0
                color: track.checked ? Tokens.accentInk : Tokens.text
                opacity: !Tokens.expressive ? 0 : track.pressed ? .1 : track.hovered ? .08 : 0
                Behavior on opacity { NumberAnimation { duration: Tokens.effectFast } }
            }
            Loader {
                anchors.centerIn: parent
                active: Tokens.expressive && track.checked
                sourceComponent: Glyph { kind: "check"; ink: Tokens.accent; size: 16; stroke: 2.5 }
            }
        }
    }
}
