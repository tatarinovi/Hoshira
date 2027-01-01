// Adapted from Yami 4.0.1 shell/src/widgets.rs graph and graph_smooth.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

// A minute of Core samples. Animation is a finite transition between two samples.
Canvas {
    id: plot
    objectName: "widgetPlot"
    required property var values
    property var spec: ({})
    readonly property string shape: spec.graph_style ?? "line"
    readonly property string motion: spec.graph_animation ?? "none"
    readonly property bool canAnimate: visible && available && !!Window.window?.visible
        && motion !== "none" && !Tokens.reducedMotion && Tokens.effectSlow > 0
    property real phase: 1
    property double timestamp: NaN
    NumberAnimation {
        id: transition
        target: plot
        property: "phase"
        from: 0
        to: 1
        duration: Tokens.effectSlow
        easing.type: Easing.OutCubic
    }
    function settle(): void {
        transition.stop();
        phase = 1;
        timestamp = times[times.length - 1] ?? NaN;
        invalidate();
    }
    // Values and timestamps are separate bindings to the same snapshot.
    // Read both after they settle. Don't replay old data on show or reconnect.
    function sample(): void {
        const end = times[times.length - 1];
        if (end === timestamp) return;
        const contiguous = times.length > 1 && times[times.length - 2] === timestamp
            && end > timestamp && end - timestamp <= 3500;
        settle();
        if (canAnimate && contiguous && (Number.isFinite(values[values.length - 1])
                || Number.isFinite(mirrored[mirrored.length - 1]))) transition.start();
    }
    property var mirrored: []
    property var times: []
    property int capacity: 31
    property color ink: Tokens.accent
    property color secondaryInk: Tokens.secondaryAccent
    readonly property color gridInk: Qt.alpha(Tokens.text, .10)
    function invalidate(): void { if (visible && available) requestPaint(); }
    onValuesChanged: invalidate()
    onMirroredChanged: invalidate()
    onCapacityChanged: invalidate()
    onTimesChanged: {
        invalidate();
        if (canAnimate) Qt.callLater(sample);
    }
    onCanAnimateChanged: settle()
    onMotionChanged: settle()
    onShapeChanged: settle()
    onPhaseChanged: invalidate()
    onInkChanged: invalidate()
    onSecondaryInkChanged: invalidate()
    onGridInkChanged: invalidate()
    onWidthChanged: invalidate()
    onHeightChanged: invalidate()
    onVisibleChanged: invalidate()
    onAvailableChanged: invalidate()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (width < 12 || height < 12 || !visible) return;
        const paired = mirrored.length > 0;
        const bottom = height - 3;
        const middle = Math.round(height / 2);
        ctx.fillStyle = gridInk;
        for (let q = 1; q <= 3; ++q)
            ctx.fillRect(0, Math.round(height * q / 4), width, 1);
        function series(points, color, baseline, top) {
            const fade = ctx.createLinearGradient(0, top, 0, baseline);
            fade.addColorStop(0, Qt.alpha(color, .4));
            fade.addColorStop(1, Qt.alpha(color, .025));
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.strokeStyle = color;
            ctx.lineWidth = 1.75;
            const end = times[times.length - 1];
            const timed = times.length === points.length && Number.isFinite(end);
            const slots = Math.max(1, capacity - 1);
            const step = (width - 6) / slots;
            const shift = motion === "scroll" && phase < 1
                ? (1 - phase) * (end - times[times.length - 2]) / 2000 : 0;
            const pulse = motion === "flicker" && phase < 1
                ? Math.sin(phase * Math.PI) : 0;
            const flash = pulse ? Qt.tint(color, Qt.alpha("white", .75 * pulse)) : color;
            const w = Math.max(2, Math.floor(width / (slots + 1) * .78));
            const span = Math.abs(top - baseline);
            const sign = top < baseline ? -1 : 1;
            let count = 0, firstX = 0, x = 0, y = 0;
            function mark(v, newest) {
                const h = v * span;
                const left = Math.round(x - w / 2);
                ctx.fillStyle = newest ? flash : color;
                if (shape === "dots") {
                    ctx.beginPath();
                    ctx.arc(x, y, Math.min(3, w * .43), 0, 2 * Math.PI);
                    ctx.fill();
                } else if (shape === "blocks") {
                    const pitch = Math.max(5, Math.ceil(span / 32));
                    const cells = Math.max(v > .01 ? 1 : 0, Math.floor(h / pitch));
                    ctx.globalAlpha = .75;
                    for (let k = 0; k < cells; ++k) {
                        if (k === cells - 1) ctx.globalAlpha = 1;
                        ctx.fillRect(left, baseline + sign*k*pitch, w, sign*(pitch - 1));
                    }
                    ctx.globalAlpha = 1;
                } else if (h > 0 || shape === "wave") {
                    const size = Math.max(2, h);
                    const center = shape === "wave" ? (top + baseline) / 2 : baseline + sign*size/2;
                    const radius = Math.min(2, size/2, w/2);
                    ctx.beginPath();
                    ctx.roundedRect(left, center-size/2, w, size, radius, radius);
                    ctx.fill();
                }
            }
            function finish() {
                if (count > 1) {
                    ctx.stroke();
                    ctx.lineTo(x, baseline);
                    ctx.lineTo(firstX, baseline);
                    ctx.closePath();
                    ctx.fillStyle = fade;
                    ctx.fill();
                }
                if (count) {
                    ctx.beginPath();
                    ctx.arc(x, y, count === 1 ? 1.8 : 2.5, 0, 2 * Math.PI);
                    ctx.fillStyle = x === width - 3 ? flash : color;
                    ctx.fill();
                }
                count = 0;
            }
            for (let i = Math.max(0, points.length - slots - 1); i < points.length; ++i) {
                let v = points[i];
                if (!Number.isFinite(v)) { finish(); continue; }
                if (timed && times[i] - times[i - 1] > 3500) finish();
                const age = timed ? (end - times[i]) / 2000 : points.length - 1 - i;
                const newest = i === points.length - 1;
                if (newest && motion === "rise" && phase < 1 && Number.isFinite(points[i-1]))
                    v = points[i-1] + (v - points[i-1]) * phase;
                v = Math.max(0, Math.min(v, 1));
                y = baseline + v * (top - baseline);
                if (shape !== "line") {
                    x = width - (age - shift + .5) * width / (slots + 1);
                    mark(v, newest);
                    continue;
                }
                x = width - 3 - (age - shift) * step;
                if (!count) {
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    firstX = x;
                } else ctx.lineTo(x, y);
                ++count;
            }
            finish();
        }
        series(values, ink, paired ? middle - 1 : bottom, 3);
        if (paired) series(mirrored, secondaryInk, middle + 1, bottom);
    }
}
