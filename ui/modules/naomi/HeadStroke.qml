pragma ComponentBehavior: Bound
import QtQuick

// Local distances are in rest-canvas pixels, independent of monitor scale.
// Only movement over the head or chest counts. Entering, hovering, idle movement,
// relocation and cursor warps cannot create affection.
QtObject {
    id: stroke
    property bool earTargets: true
    // Центр груди в той же системе координат, что и голова.
    property point chestCenter: Qt.point(320, 274)
    property bool inside: false
    property bool onHead: false
    property point previous: Qt.point(0, 0)
    property real pending: 0
    // A stroke needs sustained motion and about a tenth of the figure's height.
    property real pathLength: 0
    property real movingTime: 0
    readonly property real minimumDuration: 1.5
    readonly property bool qualified: pathLength >= 105 && movingTime >= minimumDuration
    property real quiet: 2
    property real energy: 0
    property real intensity: 0
    property real side: 0
    property real tilt: 0
    property real hair: 0
    property real attention: 0
    property real close: 0
    property real brow: 0
    property real smile: 0
    property real warmth: 0
    property real ears: 0
    property real nod: 0
    property real shy: 0
    property real reach: 0
    property real lift: 0
    property real hug: 0
    property real drape: 0
    property real farEar: 0

    function ease(a: real, b: real, value: real): real {
        const u = Math.max(0, Math.min(1, (value - a) / (b - a)));
        return u * u * (3 - 2 * u);
    }
    function follow(value: real, target: real, dt: real, tau: real): real {
        const result = target + (value - target) * Math.exp(-dt / tau);
        return Math.abs(result) < 0.00001 ? 0 : result;
    }
    function resetMotion(): void {
        pending = 0;
        pathLength = 0;
        movingTime = 0;
    }
    function leave(): void {
        inside = false;
        onHead = false;
        resetMotion();
    }
    function sample(x: real, y: real): void {
        // Crown, ears, temple locks. Follow the head lean but measure motion
        // in fixed coordinates, so tilting never feeds back into the gesture.
        const dx = (x - 320 - 87 * tilt - reach * 12) / 88;
        const localY = y - nod + lift * 5;
        const dy = earTargets ? (localY - 119) / 91 : (localY - 129) / 81;
        const ear = earTargets && Math.abs(dx) < .78 && y >= 34 && y < 97;
        const head = dx * dx + dy * dy <= 1 || ear;
        const chestX = (x - chestCenter.x) / 78;
        const chestY = (y - chestCenter.y) / 80;
        if (!Number.isFinite(x + y) || (!head && chestX * chestX + chestY * chestY > 1)) {
            leave();
            return;
        }
        onHead = head;
        if (inside) {
            const distance = Math.hypot(x - previous.x, y - previous.y);
            if (distance < 4) return;
            if (distance < 105) pending += distance;
            else resetMotion();
        }
        previous = Qt.point(x, y);
        inside = true;
    }
    function advance(dt: real): void {
        if (pending > 0) {
            // Count time between moves, never the pause before the first one.
            if (pathLength > 0) movingTime = Math.min(minimumDuration, movingTime + quiet + dt);
            pathLength = Math.min(105, pathLength + pending);
            if (qualified) energy = Math.min(1, energy + Math.min(pending, 640 * dt) / 265);
            quiet = 0;
        } else {
            quiet += dt;
            if (!inside || quiet > .19) {
                if (pathLength > 0) resetMotion();
                energy = Math.max(0, energy - dt * (inside ? .65 : 1.02));
            }
        }
        pending = 0;
        intensity = follow(intensity, energy, dt, .062);
        const i = intensity;
        const noticing = ease(.01, .12, i) * (1 - ease(.24, .48, i));
        const enjoy = ease(.16, .75, i);
        const relax = ease(.69, .97, i);
        // Keep the last side through release. The short upward glance and
        // the averted gaze only happen on the way into the gesture.
        const engaged = qualified && quiet < .21;
        if (engaged) {
            const direction = Math.tanh((previous.x - 320) / 29);
            side = follow(side, direction, dt, .23);
        } else if (i < .08) side = follow(side, 0, dt, .14);
        attention = follow(attention, engaged ? noticing : 0, dt, .078);
        shy = follow(shy, engaged ? ease(.21, .49, i) * (1 - relax) : 0, dt, .095);
        tilt = follow(tilt, Math.tanh(1.6 * side) * (.23 * enjoy + .066 * relax + .065 * shy), dt, .135);
        reach = follow(reach, side * ease(.04, .66, i), dt, .105);
        lift = follow(lift, ease(.09, .72, i) * (.6 + .4 * ease(153, 55, previous.y)), dt, .116);
        hug = follow(hug, .89 * enjoy + .11 * relax, dt, .137);
        drape = follow(drape, hug, dt, .16);
        hair = follow(hair, tilt, dt, .142);
        nod = follow(nod, -3.4 * attention + 4.5 * shy + 1.8 * relax, dt, .106);
        const fold = -.14 * attention + .64 * enjoy + .36 * relax;
        ears = follow(ears, fold, dt, .089);
        farEar = follow(farEar, fold, dt, .125);
        close = follow(close, .50 * ease(.26, .63, i) + .50 * relax, dt, .062);
        brow = follow(brow, .9 * attention + .78 * shy + .26 * enjoy, dt, .095);
        smile = follow(smile, .4 * enjoy + .6 * relax, dt, .116);
        warmth = follow(warmth, .65 * ease(.19, .66, i) + .175 * shy, dt, .132);
    }
}
