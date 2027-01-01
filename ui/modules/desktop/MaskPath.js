.pragma library

// Trendorin/yami 4.0.1 shell/src/maskedit.rs simplify_stroke and chaikin_closed.
// MIT, Copyright (c) 2026 Trendorin and the yami contributors. See LICENSES/Yami-MIT.txt.
function append(points, x, y, width, height, step) {
    const u = Math.max(0, Math.min(1, x / width));
    const v = Math.max(0, Math.min(1, y / height));
    const last = points[points.length - 1];
    if (last && Math.hypot((last[0]-u) * width, (last[1]-v) * height) < step) return;
    points.push([u, v]);
}

function smoothClosed(points) {
    for (let pass = 0; pass < 3 && points.length <= 8192; ++pass) {
        const next = [];
        for (let i = 0; i < points.length; ++i) {
            const a = points[i], b = points[(i+1) % points.length];
            next.push([.75*a[0]+.25*b[0], .75*a[1]+.25*b[1]],
                      [.25*a[0]+.75*b[0], .25*a[1]+.75*b[1]]);
        }
        points = next;
    }
    return points;
}

function stroke(ctx, op, w, h, open, color) {
    const points = op.points;
    const r = op.radius * Math.min(w,h);
    ctx.globalCompositeOperation = op.erase && !open ? "destination-out" : "source-over";
    ctx.fillStyle = color;
    ctx.strokeStyle = open ? "#ffffff" : color;
    ctx.lineWidth = open ? 2 : r*2;
    ctx.lineCap = "round";
    ctx.lineJoin = "round";
    ctx.beginPath();
    ctx.moveTo(points[0][0]*w, points[0][1]*h);
    for (let i = 1; i < points.length; ++i) ctx.lineTo(points[i][0]*w, points[i][1]*h);
    if (op.tool === "lasso" && !open) {
        ctx.closePath();
        ctx.fill();
    } else if (points.length === 1 && !open) {
        ctx.arc(points[0][0]*w, points[0][1]*h, r, 0, Math.PI*2);
        ctx.fill();
    } else ctx.stroke();
}
