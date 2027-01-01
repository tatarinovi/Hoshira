// Adapted from Yami 4.0.1 shell/src/widgets.rs graph_smooth.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

// A minute of Core samples. Draw only on new data, theme or geometry changes.
Canvas {
    id: plot
    required property var values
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
    onTimesChanged: invalidate()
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
            let count = 0, firstX = 0, x = 0, y = 0;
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
                    ctx.fillStyle = color;
                    ctx.fill();
                }
                count = 0;
            }
            for (let i = Math.max(0, points.length - slots - 1); i < points.length; ++i) {
                const v = points[i];
                if (!Number.isFinite(v)) { finish(); continue; }
                if (timed && times[i] - times[i - 1] > 3500) finish();
                const age = timed ? (end - times[i]) / 2000 : points.length - 1 - i;
                x = width - 3 - age * (width - 6) / slots;
                y = baseline + Math.max(0, Math.min(v, 1)) * (top - baseline);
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
