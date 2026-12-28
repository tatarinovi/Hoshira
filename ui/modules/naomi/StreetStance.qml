import QtQuick

// Share the figure's clock. Swap the two rigid body layers only off screen.
QtObject {
    required property real phase
    required property bool enabled
    required property bool listening
    required property bool busy
    required property real glanceTime

    // 0: leaning, 1: hands in pockets, 2: hands behind back.
    property int pose: 0
    // Latch the earcups while the hands are in pockets or behind the back.
    // Only the leaning drawing has a complete arm rig for the gesture.
    property bool worn: false
    property real nextChange: 38 + Math.random() * 24
    property real started: -1
    property bool swapped: false
    readonly property bool changing: started >= 0
    readonly property real elapsed: changing ? phase - started : 0
    // Full clearance from 0.30 to 0.38. Slow down as the new pose settles.
    readonly property real travel: !changing ? 0 : Math.min(1, elapsed / 0.30,
        Math.max(0, (0.76 - elapsed) / 0.38))
    readonly property real shift: travel * travel * (3 - 2 * travel)
    readonly property real lift: 13 * Math.sin(Math.PI * shift)
    readonly property real sway: (swapped ? 1 : -1) * lift / 8

    onEnabledChanged: {
        if (!enabled) {
            started = -1;
            pose = 0;
        }
    }
    onPhaseChanged: {
        if (!enabled) return;
        if (!changing) {
            const needHands = pose !== 0 && listening !== worn;
            if (busy || (!needHands && phase < nextChange)) return;
            if (glanceTime > 0.18 && glanceTime < 4.8) return;
            if (pose === 0) worn = listening;
            swapped = false;
            started = phase;
            return;
        }
        const dt = phase - started;
        if (!swapped && dt >= 0.34) {
            pose = listening !== worn ? 0 : (pose + 1) % 3;
            swapped = true;
        }
        if (dt >= 0.76) {
            started = -1;
            nextChange = phase + 38 + Math.random() * 24;
        }
    }
}
