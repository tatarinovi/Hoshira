// Leave inline components unbound so SettingToggle can instantiate Track.
import QtQuick

ActionButton {
    id: toggle
    required property bool checkedState
    implicitWidth: Tokens.expressive ? 60 : 44
    implicitHeight: Tokens.expressive ? 48 : 36
    opacity: enabled || Tokens.expressive ? 1 : 0.45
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
            focused: toggle.visualFocus
        }
    }

    // Settings rows own the click target and focus. Share only the visual track.
    component Track: Rectangle {
        id: track
        required property bool checked
        required property bool pressed
        required property bool hovered
        property bool focused: false
        readonly property bool interacting: enabled && (pressed || hovered || focused)
        property bool settingsRow: false
        implicitWidth: Tokens.expressive ? 52 : settingsRow ? 42 : 36
        implicitHeight: Tokens.expressive ? 32 : settingsRow ? 24 : 21
        radius: Tokens.expressive ? height / 2 : settingsRow ? Tokens.radius : Tokens.corner(11)
        border.width: Tokens.expressive && !checked ? 2 : 0
        border.color: enabled ? Tokens.outline : Qt.alpha(Tokens.text, .12)
        color: Tokens.expressive ? (!enabled ? Qt.alpha(Tokens.text, checked ? .12 : .04)
            : checked ? Tokens.accent : Tokens.surfaceHighest) : checked ? Tokens.accent
            : settingsRow ? Tokens.track : Qt.alpha(Tokens.text, hovered ? 0.3 : 0.18)
        Behavior on color { ColorAnimation { duration: Tokens.expressive ? Tokens.effectFast : Tokens.fade } }
        Rectangle {
            property real centerX: track.checked ? track.width - track.height / 2 : track.height / 2
            // The spring may overshoot during a fast reversal. Keep the thumb inside the track.
            x: Tokens.expressive ? Math.max(2, Math.min(track.width - width - 2, centerX - width / 2)) : centerX - width / 2
            y: (track.height - height) / 2
            property real diameter: track.pressed ? 28 : track.checked ? 24 : 16
            width: Tokens.expressive ? Math.min(28, diameter) : track.settingsRow ? 18 : 15
            height: width
            radius: width / 2
            color: !Tokens.expressive ? (track.checked ? Tokens.accentInk : Tokens.text)
                : !track.enabled ? (track.checked ? Tokens.panel : Qt.alpha(Tokens.text, .38))
                : track.checked ? (track.interacting ? Tokens.primaryContainer : Tokens.accentInk)
                : track.interacting ? Tokens.muted : Tokens.outline
            Behavior on color {
                enabled: Tokens.expressive
                ColorAnimation { duration: Tokens.effectFast }
            }
            Behavior on diameter {
                enabled: Tokens.expressive && Tokens.spatialFast > 0
                SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.1 }
            }
            Behavior on centerX {
                NumberAnimation {
                    duration: Tokens.expressive ? Tokens.spatialFast : Tokens.fade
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
                z: -1
                color: track.checked ? Tokens.accent : Tokens.text
                opacity: !Tokens.expressive || !track.interacting ? 0 : track.pressed || track.focused ? .1 : .08
                Behavior on opacity { NumberAnimation { duration: Tokens.effectFast } }
            }
            Loader {
                anchors.centerIn: parent
                active: Tokens.expressive && track.checked
                sourceComponent: Glyph { kind: "check"; ink: enabled ? Tokens.accent : Qt.alpha(Tokens.text, .38); size: 16; stroke: 2.5 }
            }
        }
    }
}
