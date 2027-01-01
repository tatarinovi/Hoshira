pragma ComponentBehavior: Bound
import QtQuick

// Ambient desktop layer, inspired by Yami festive.rs. No input surface, timers
// or full-screen Canvas. The owner unloads the delegates while motion is paused.
Item {
    id: sky
    required property string kind
    readonly property bool rain: kind === "rain"
    readonly property bool petals: kind === "sakura"
    readonly property bool glow: kind === "fireflies"
    clip: true
    Repeater {
        model: Math.min(104, Math.max(12, Math.round(sky.width * sky.height / (sky.rain ? 26000 : 45000))))
        Item {
            id: flake
            required property int index
            readonly property real depth: ((index*37)%97)/97
            readonly property real origin: ((index*61)%107)/107
            readonly property int period: Math.round((sky.rain ? 1100 : sky.glow ? 25000 : 14500)*(1.35-depth*.65))
            // A live preview can change kind while the animation is running.
            // Bind direction to the current effect instead of caching pixel endpoints.
            property real phase: origin
            y: (sky.glow ? 1 - phase : phase) * (sky.height + 80) - 40
            x: origin*(sky.width+120)-60
            opacity: .27+depth*.49
            SequentialAnimation on phase {
                id: travel
                running: sky.visible
                NumberAnimation { from: flake.origin; to: 1; duration: Math.round(flake.period*(1-flake.origin)) }
                NumberAnimation { from: 0; to: 1; duration: flake.period; loops: Animation.Infinite }
            }
            onPeriodChanged: if (travel.running) travel.restart()
            Rectangle {
                id: particle
                readonly property real span: sky.rain ? 0 : 15+flake.depth*37
                width: sky.rain ? 1+flake.depth : (sky.petals ? 8 : 3)+flake.depth*5
                height: sky.rain ? 12+flake.depth*20 : width*(sky.petals ? .57 : 1)
                radius: width/2
                topLeftRadius: sky.petals ? 0 : radius
                color: sky.rain ? "#afcfe7" : sky.petals ? (flake.index%2 ? "#ffb3c8" : "#ffe0eb") : sky.glow ? "#ffe89b" : "#f6fbff"
                Rectangle {
                    visible: sky.glow
                    anchors.centerIn: parent
                    width: parent.width*2.5
                    height: width
                    radius: width/2
                    opacity: .18
                    color: parent.color
                }
                SequentialAnimation on x {
                    running: sky.visible && !sky.rain
                    loops: Animation.Infinite
                    NumberAnimation { to: particle.span; duration: 1600+flake.index*21; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -particle.span; duration: 1600+flake.index*21; easing.type: Easing.InOutSine }
                }
                RotationAnimation on rotation {
                    running: sky.visible && sky.petals
                    from: flake.index*17
                    to: flake.index*17+360
                    duration: 3400+flake.index*51
                    loops: Animation.Infinite
                    direction: RotationAnimation.Numerical
                }
            }
        }
    }
}
