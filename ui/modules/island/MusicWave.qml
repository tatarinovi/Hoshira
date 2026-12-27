pragma ComponentBehavior: Bound
import QtQuick
import "../../design"

// Static artwork. Repaint on a palette change, never on a playback tick.
Canvas {
    id: wave
    readonly property color accent: Tokens.accent
    readonly property color base: Tokens.panel
    readonly property color light: Tokens.text
    readonly property real hue: Math.max(0, accent.hslHue)
    onAccentChanged: requestPaint()
    onBaseChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (width < 2 || height < 2)
            return;
        const glow = Qt.hsla((hue + 0.26) % 1, 0.75, 0.78, 1);
        const coral = Qt.hsla((hue + 0.56) % 1, 0.92, 0.78, 1);
        const cloud = ctx.createLinearGradient(0, 0, width, height);
        cloud.addColorStop(0, base);
        cloud.addColorStop(0.7, Qt.tint(base, Qt.alpha(glow, 0.26)));
        cloud.addColorStop(1, Qt.tint(base, Qt.alpha(accent, 0.16)));
        ctx.fillStyle = cloud;
        ctx.roundedRect(0, 0, width, height, Tokens.radius, Tokens.radius);
        ctx.fill();
        ctx.clip();
        const ribbon = ctx.createLinearGradient(0, 0, width, 0);
        ribbon.addColorStop(0, base);
        ribbon.addColorStop(0.3, glow);
        ribbon.addColorStop(0.45, coral);
        ribbon.addColorStop(0.52, light);
        ribbon.addColorStop(0.62, glow);
        ribbon.addColorStop(0.84, accent);
        ribbon.addColorStop(1, light);
        ctx.strokeStyle = ribbon;
        for (let i = -22; i <= 22; ++i) {
            const t = i / 22;
            ctx.globalAlpha = 0.24 * (1 - Math.abs(t)) + 0.015;
            ctx.lineWidth = Math.max(1, height / 55);
            ctx.beginPath();
            ctx.moveTo(0, (0.56 + 0.12 * t) * height);
            ctx.bezierCurveTo(width * 0.25, height * (0.33 + t * 0.33),
                              width * 0.28, height * (1.3 + t * 0.3),
                              width * 0.5, height * (0.48 - t * 0.11));
            ctx.bezierCurveTo(width * 0.69, height * (-0.3 + t * 0.42),
                              width * 0.7, height * (1.48 - t * 0.75),
                              width * 1.05, height * (-0.11 + t * 0.45));
            ctx.stroke();
        }
    }
}
