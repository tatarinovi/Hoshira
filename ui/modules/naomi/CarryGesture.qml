pragma ComponentBehavior: Bound
import QtQuick

// All motion is local to one output, in logical pixels. Keep the figure's
// home separate from the transient grip and flight back to it.
MouseArea {
    id: carry
    required property real homeX
    required property real homeY
    required property real windowX
    required property real windowY
    required property real figureWidth
    required property bool animated
    required property point absolute

    property int owner: Qt.NoButton
    property bool trackingOutput: false
    property point press
    property point grabOrigin
    property point target
    property point start
    property point location
    property bool dragging: false
    property bool returning: false
    property real elapsed: 0
    property real duration: 0
    property real rise: 0
    property real velocity: 0
    property real swing: 0
    property real turn: 0
    readonly property bool turning: owner === Qt.RightButton
    readonly property bool busy: dragging || returning || turning || turn !== 0
    readonly property bool held: animated && (dragging || (returning && elapsed < .075))
    readonly property int figureX: Math.round(busy ? location.x : homeX)
    readonly property int figureY: Math.round(busy ? location.y : homeY)
    acceptedButtons: animated ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
    preventStealing: true

    function reset(): void {
        owner = Qt.NoButton;
        dragging = false;
        returning = false;
        turn = 0;
        swing = velocity = 0;
    }
    onEnabledChanged: if (!enabled) reset()
    onHomeXChanged: reset()
    onHomeYChanged: reset()
    onAnimatedChanged: reset()
    onPressed: event => {
        // The first pressed button owns this gesture until its own release.
        if (owner !== Qt.NoButton) return;
        if (busy) {
            event.accepted = false;
            return;
        }
        grabOrigin = Qt.point(windowX, windowY);
        press = target = Qt.point(grabOrigin.x + event.x, grabOrigin.y + event.y);
        location = Qt.point(homeX, homeY);
        trackingOutput = false;
        owner = event.button;
    }
    onPositionChanged: event => {
        if (owner === Qt.NoButton || !pressed || trackingOutput) return;
        // Niri's implicit grab stays relative to the original layer origin,
        // even after several commits changing its current margins.
        target = Qt.point(grabOrigin.x + event.x, grabOrigin.y + event.y);
        if (!turning && !dragging && Math.hypot(target.x - press.x, target.y - press.y) >= 5) {
            elapsed = 0;
            dragging = true;
        }
    }
    // A layer-surface move may still be waiting for its compositor commit.
    // Once a fresh output-local sample arrives, ignore the old window's
    // relative motion events. The native grab alone also works without it.
    onAbsoluteChanged: {
        trackingOutput = dragging && absolute.x >= 0 && absolute.y >= 0;
        if (trackingOutput) target = absolute;
    }
    function release(): void {
        owner = Qt.NoButton;
        if (!dragging) return;
        if (!animated || !enabled) {
            reset();
            return;
        }
        start = location;
        const distance = Math.hypot(homeX - start.x, homeY - start.y);
        duration = .49 + Math.min(.41, distance / (height * 6));
        rise = Math.min(homeY / 4, height * .32, distance * .18);
        elapsed = 0;
        returning = true;
        dragging = false;
    }
    onReleased: event => {
        if (event.button === owner) release();
    }
    onCanceled: release()

    function ease(t: real): real {
        return t >= 1 ? 1 : t * t * (3 - 2 * t);
    }
    function tick(dt: real): void {
        if (turning || turn !== 0) {
            // Horizontal displacement from the original press, not a sum of
            // motion events. Holding still keeps the requested view fixed.
            const dx = target.x - press.x;
            const ratio = Math.max(0, Math.abs(dx) - 2) / (figureWidth * .29);
            const goal = turning ? Math.sign(dx) * Math.min(1, ratio) : 0;
            const next = goal + (turn - goal) * Math.exp(-dt / (turning ? .057 : .08));
            turn = Math.abs(next - goal) < .001 ? goal : next;
            return;
        }
        elapsed += dt;
        if (dragging) {
            // Start exactly where the press occurred. As the arms rise,
            // transfer the grip to (210, 24) in the 420 x 1044 canvas.
            const t = animated ? ease(elapsed / .34) : 0;
            // Clamp the grip to this output. The feet may briefly hang past
            // its bottom edge while the hands stay attached to the pointer.
            const x = Math.max(0, Math.min(homeX + figureWidth - 1, target.x));
            const y = Math.max(0, Math.min(homeY + height - 1, target.y));
            const next = Qt.point(x - (press.x - homeX) * (1 - t) - figureWidth / 2 * t,
                y - (press.y - homeY) * (1 - t) - height * (24 / 1044) * t);
            if (animated) velocity -= (next.x - location.x) / height * 18;
            location = next;
        } else if (returning) {
            const t = ease(elapsed / duration);
            location = Qt.point(start.x + (homeX - start.x) * t,
                start.y + (homeY - start.y) * t - 4 * rise * t * (1 - t));
            if (t >= 1) reset();
        }
        // A damped pendulum, excited by pointer displacement. Integrate
        // in short steps so slow frames cannot destabilise the response.
        let v = Math.max(-13, Math.min(13, velocity)), s = swing;
        for (let rest = dt; rest > 0; rest -= .01) {
            const h = Math.min(rest, .01);
            v -= (83 * s + (dragging ? 6.8 : 13) * v) * h;
            s = Math.max(-1, Math.min(1, s + v * h));
        }
        swing = s;
        velocity = v;
    }
    FrameAnimation {
        running: carry.busy
        onTriggered: carry.tick(Math.min(.05, frameTime))
    }
}
