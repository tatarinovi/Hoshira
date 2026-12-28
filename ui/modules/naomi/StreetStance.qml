import QtQuick

// 0: leaning, 1: hands in pockets, 2: hands behind back.
// Reuse the same step in reverse. A is the natural link between 0 and 2.
QtObject {
    required property real phase
    required property bool enabled
    required property bool listening
    required property bool busy
    required property real glanceTime
    required property real interval

    property int pose: 0
    property int destination: 0
    property int direction: 1
    property bool worn: false
    property bool requested: false
    property real nextChange: 38 + Math.random() * 24
    property real started: 0
    readonly property bool changing: pose !== destination
    readonly property int pair: Math.min(pose, destination)
    readonly property real duration: pair === 0 ? 1.15 : 1
    // Reserve the edges for the live torso to leave and regain its idle
    // tilt. In between, each baked interval lasts one 60 Hz display tick.
    readonly property int rows: pair === 0 ? 6 : 5
    readonly property int lastFrame: 10 * rows - 1
    // Use whole ticks on both paths to avoid half-frame rounding on return.
    readonly property real lift: 5 / 60
    readonly property real landing: lift + lastFrame / 60
    readonly property real elapsed: changing ? phase - started : 0
    readonly property real progress: Math.max(0, Math.min(1, (elapsed - lift) / (landing - lift)))
    readonly property int frame: Math.round(lastFrame * (pose < destination ? progress : 1 - progress))
    readonly property bool moving: changing && frame > 0 && frame < lastFrame
    // Load the resting layers under the moving body before the foot lands.
    readonly property int restingPose: progress > 0.5 ? destination : pose
    readonly property real idle: Math.min(1, Math.max(0, 1 - elapsed / lift,
        (elapsed - landing) / (duration - landing)))
    readonly property real sway: idle * idle * (3 - 2 * idle)
    readonly property real position: pose + (destination - pose) * progress * progress * (3 - 2 * progress)
    readonly property real weight: Math.sin(Math.PI * progress)

    function blend(lean: real, pockets: real, back: real): real {
        return position < 1 ? lean + (pockets - lean) * position : pockets + (back - pockets) * (position - 1);
    }
    function nextPose(): void {
        if (enabled) {
            requested = true;
        } else {
            // Manual selection still works with reduced motion.
            if (pose === 0) direction = 1;
            if (pose === 2) direction = -1;
            destination = pose + direction;
            pose = destination;
            worn = listening;
        }
    }
    onEnabledChanged: {
        if (!enabled) {
            requested = false;
            pose = 0;
            destination = 0;
        }
    }
    onPhaseChanged: {
        if (!enabled) return;
        if (changing) {
            if (phase - started >= duration) {
                pose = destination;
                nextChange = phase + 38 + Math.random() * 24;
            }
            return;
        }
        // Only the leaning drawing has both hands free to put the headset on.
        const needHands = pose !== 0 && listening !== worn;
        if (busy || (!needHands && !requested && phase < nextChange)) return;
        if (!requested && !needHands && (glanceTime < 4.8 || glanceTime > interval - 0.2)) return;
        if (!needHands) requested = false;
        if (pose === 0) worn = listening;
        if (pose === 0) direction = 1;
        if (pose === 2 || needHands) direction = -1;
        started = phase;
        destination = pose + direction;
    }
}
