import QtQuick

// 0: leaning, 1: hands in pockets, 2: hands behind back.
QtObject {
    required property real phase
    required property bool enabled
    required property bool listening
    required property bool busy
    required property real glanceTime
    required property real interval

    property int pose: 0
    property int destination: 0
    readonly property int direction: pose < destination ? 1 : -1
    property bool worn: false
    property int requested: -1
    property real nextChange: 38 + Math.random() * 24
    property real started: 0
    readonly property bool changing: pose !== destination
    readonly property bool across: Math.abs(destination - pose) === 2
    readonly property bool edge: pose === 0 || destination === 0
    readonly property string sheet: across ? "step-across" : edge ? "step-out" : "step-in"
    readonly property real duration: Math.max(1, landing + lift)
    // Reserve the edges for the live torso to leave and regain its idle
    // tilt. In between, each baked interval lasts one 60 Hz display tick.
    readonly property int rows: across ? 8 : edge ? 6 : 5
    readonly property int lastFrame: 10 * rows - 1
    // Use whole ticks in either direction to avoid half-frame rounding on return.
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
    readonly property real travel: progress * progress * (3 - 2 * progress)
        + (across ? direction * 0.22 * weight * weight : 0)
    readonly property real weight: Math.sin(Math.PI * progress)

    function blend(lean: real, pockets: real, back: real): real {
        const start = pose === 0 ? lean : pose === 1 ? pockets : back;
        const end = destination === 0 ? lean : destination === 1 ? pockets : back;
        return start + (end - start) * travel;
    }
    function otherPose(current: int): int {
        return (current + (Math.random() < 0.5 ? 1 : 2)) % 3;
    }
    function nextPose(): void {
        requestPose(otherPose(destination));
    }
    function requestPose(target: int): void {
        if (target < 0 || target > 2 || target === destination) return;
        if (enabled) {
            requested = target;
        } else {
            // Manual selection still works with reduced motion.
            destination = target;
            pose = target;
            worn = listening;
        }
    }
    onEnabledChanged: {
        if (!enabled) {
            requested = -1;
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
        if (busy) return;
        if (!needHands && requested < 0
                && (phase < nextChange || glanceTime < 4.8 || glanceTime > interval - 0.2)) return;
        if (pose === 0) worn = listening;
        started = phase;
        destination = needHands ? 0 : requested >= 0 ? requested : otherPose(pose);
        if (!needHands || requested === 0) requested = -1;
    }
}
