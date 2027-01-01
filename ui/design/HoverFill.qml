import QtQuick

// Interpolate premultiplied channels. Animating raw RGB and alpha separately
// can make the composited colour overshoot both endpoints during a hover.
Rectangle {
    required property color targetColor
    property color premultiplied: Qt.rgba(targetColor.r * targetColor.a,
                                        targetColor.g * targetColor.a,
                                        targetColor.b * targetColor.a, targetColor.a)
    Behavior on premultiplied {
        ColorAnimation {
            duration: Tokens.fade
            easing.type: Tokens.expressive ? Easing.OutCubic : Easing.Linear
        }
    }
    color: premultiplied.a > 0 ? Qt.rgba(premultiplied.r / premultiplied.a,
                                         premultiplied.g / premultiplied.a,
                                         premultiplied.b / premultiplied.a, premultiplied.a) : "transparent"
}
