pragma ComponentBehavior: Bound
import QtQuick

// Local distances are in rest-canvas pixels, independent of monitor scale.
// Only movement INSIDE the head counts. Entering, hovering, idle movement,
// relocation and cursor warps cannot create affection.
QtObject {
    id: stroke
    property bool inside: false
    property point previous: Qt.point(0, 0)
    property real pending: 0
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

    function ease(a: real, b: real, value: real): real {
        const u = Math.max(0, Math.min(1, (value - a) / (b - a)));
        return u * u * (3 - 2 * u);
    }
    function follow(value: real, target: real, dt: real, tau: real): real {
        const result = target + (value - target) * Math.exp(-dt / tau);
        return Math.abs(result) < 0.00001 ? 0 : result;
    }
    function leave(): void {
        inside = false;
        pending = 0;
    }
    function sample(x: real, y: real): void {
        // Crown, ears, temple locks. Follow the head lean but measure motion
        // in fixed coordinates, so tilting never feeds back into the gesture.
        const dx = (x - 320 - 87 * tilt) / 88;
        const dy = (y - 119 - nod) / 91;
        if (!Number.isFinite(x + y) || (dx * dx + dy * dy > 1 && !(Math.abs(dx) < .78 && y >= 34 && y < 97))) {
            leave();
            return;
        }
        if (inside) {
            const distance = Math.hypot(x - previous.x, y - previous.y);
            if (distance < 0.65) return;
            if (distance < 105) pending += distance;
        }
        previous = Qt.point(x, y);
        inside = true;
    }
    function advance(dt: real): void {
        if (pending > 0) {
            energy = Math.min(1, energy + Math.min(pending, 520 * dt) / 530);
            quiet = 0;
        } else {
            quiet += dt;
            if (!inside || quiet > .19) energy = Math.max(0, energy - dt * (inside ? .48 : .72));
        }
        pending = 0;
        intensity = follow(intensity, energy, dt, .09);
        const i = intensity;
        const noticing = ease(.01, .15, i) * (1 - ease(.24, .55, i));
        const enjoy = ease(.18, .76, i);
        const relax = ease(.68, .97, i);
        // Don't play the initial upward glance again on release.
        const engaged = inside && quiet < .21;
        if (engaged) {
            const direction = Math.tanh((previous.x - 320) / 25);
            side = follow(side, direction, dt, .32);
        } else if (i < .08) side = follow(side, 0, dt, .14);
        attention = follow(attention, engaged ? noticing : 0, dt, .115);
        tilt = follow(tilt, side * (.21 * enjoy + .047 * relax), dt, .19);
        hair = follow(hair, tilt, dt, .16);
        nod = follow(nod, -3.3 * attention + 2.3 * enjoy + 1.6 * relax, dt, .15);
        ears = follow(ears, -.17 * attention + .23 * enjoy + .32 * relax, dt, .105);
        close = follow(close, .53 * ease(.27, .68, i) + .47 * relax, dt, .075);
        brow = follow(brow, .89 * attention + .4 * enjoy, dt, .12);
        smile = follow(smile, ease(.19, .78, i), dt, .14);
        warmth = follow(warmth, ease(.24, .88, i), dt, .24);
    }
}
