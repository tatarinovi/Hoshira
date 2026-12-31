// SPDX-License-Identifier: GPL-3.0-only
// Hoshira, 2026-12-31: scanline polygon fill and per-segment capsule bounds.
// Pixel renderer for the island fox. Pure function: pose in, 52x30 palette ids out.
// Shapes are rasterised by pixel centres, so the result is crisp at 1x and
// deterministic for tests. Palette ids are mapped to tokens by Fox.qml.
var W = 52, H = 30
// Palette ids.
var EMPTY = 0, BODY = 1, LIGHT = 2, DARK = 3, SHADE = 4, TAIL = 5, TAIL_TIP = 6, EYE = 7

function lerp(a, b, t) { return a + (b - a) * t }
function lerpPt(a, b, t) { return [lerp(a[0], b[0], t), lerp(a[1], b[1], t)] }

// Only measure() needs the off-screen cells. Draw directly into the visible
// grid for animation, with no separate per-pixel JS clear or crop pass.
function draw(pose, margin) {
    var BW = W + 2 * margin
    var buf = new Array(BW * (H + 2 * margin)).fill(EMPTY)
    var rest = pose.rest === undefined ? 1 : pose.rest
    var up = 1 - rest                       // 0 lying, 1 on paws
    var walk = (pose.walk || 0) * up
    var stride = pose.stride || 0
    var breath = pose.breath || 0
    var look = pose.head || 0
    var px = pose.x || 0, py = pose.y || 0

    function poly(pts) { return { polygon: pts } }
    function chain(pts) { return { chain: pts } }

    // Test each capsule only inside its own bounds. Paint in the same layer:
    // overlapping segments always use the same colour and coat mask.
    function paintChain(pts, color, over) {
        for (var i = 0; i < pts.length; i++) {
            var a = pts[i], b = pts[i + 1] || a
            var ax = a[0], ay = a[1], radius = a[2], dr = b[2] - radius
            var dx = b[0] - ax, dy = b[1] - ay, l2 = dx * dx + dy * dy
            var xa = Math.max(-margin, Math.ceil(Math.min(a[0] - a[2], b[0] - b[2]) - 0.5))
            var xb = Math.min(W + margin - 1, Math.floor(Math.max(a[0] + a[2], b[0] + b[2]) - 0.5))
            var ya = Math.max(-margin, Math.ceil(Math.min(a[1] - a[2], b[1] - b[2]) - 0.5))
            var yb = Math.min(H + margin - 1, Math.floor(Math.max(a[1] + a[2], b[1] + b[2]) - 0.5))
            for (var y = ya; y <= yb; y++) {
                var cy = y + 0.5, projectionY = (cy - ay) * dy
                var at = (y + margin) * BW + xa + margin
                for (var x = xa; x <= xb; x++, at++) {
                    var ink = buf[at]
                    if (ink === color || (over && over.indexOf(ink) < 0)) continue
                    var cx = x + 0.5
                    var t = l2 > 0 ? ((cx - ax) * dx + projectionY) / l2 : 0
                    if (t < 0) t = 0
                    if (t > 1) t = 1
                    var ex = ax + dx * t - cx, ey = ay + dy * t - cy
                    if (Math.sqrt(ex * ex + ey * ey) <= radius + dr * t) buf[at] = color
                }
            }
        }
    }

    // Even-odd fill. A row crosses each edge at most once, independent of the
    // width of the polygon. Keep the original half-open pixel-centre rule.
    function paint(shape, color, over) {
        if (shape.chain) return paintChain(shape.chain, color, over)
        var pts = shape.polygon, lo = H + margin, hi = -margin
        for (var k = 0; k < pts.length; k++) {
            lo = Math.min(lo, pts[k][1])
            hi = Math.max(hi, pts[k][1])
        }
        var first = Math.max(-margin, Math.ceil(lo - 0.5))
        var end = Math.min(H + margin, Math.ceil(hi - 0.5))
        var crossings = []
        for (var y = first; y < end; y++) {
            var cy = y + 0.5, n = 0
            for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
                var a = pts[i], b = pts[j]
                if ((a[1] > cy) === (b[1] > cy)) continue
                var edge = (b[0] - a[0]) * (cy - a[1]) / (b[1] - a[1]) + a[0]
                var p = n++
                while (p > 0 && crossings[p - 1] > edge) {
                    crossings[p] = crossings[p - 1]
                    p--
                }
                crossings[p] = edge
            }
            for (var c = 0; c < n; c += 2) {
                var left = Math.max(-margin, Math.ceil(crossings[c] - 0.5))
                var right = Math.min(W + margin, Math.ceil(crossings[c + 1] - 0.5))
                var row = (y + margin) * BW + margin
                for (var x = left; x < right; x++)
                    if (!over || over.indexOf(buf[row + x]) >= 0) buf[row + x] = color
            }
        }
    }
    function mixPts(lying, standing) { return lying.map(function (p, i) { return lerpPt(p, standing[i], up) }) }

    // --- Torso: rump, back, shoulder, chest, tucked belly. -----------------------------
    var lift = breath * 0.8
    var torsoLying = [[12, 30], [10, 24], [14, 18.5], [21, 16.5], [29, 18], [35, 23], [35, 30], [26, 30], [18, 30]]
    var torsoStanding = [[14.5, 22.5], [13, 18], [16.5, 14], [24, 12.5], [32, 11], [37.5, 14], [36.5, 21.5], [25, 20], [18.5, 21.8]]
    var torso = mixPts(torsoLying, torsoStanding)
    torso[2][1] -= lift * 0.5; torso[3][1] -= lift; torso[4][1] -= lift * 0.7
    var torsoShape = poly(torso)

    // --- Legs: hip, joint, foot. Diagonal pairs in antiphase. ----------------------------
    function leg(lyingHip, lyingFoot, hipX, phase, bendX, color, sockColor, hipR) {
        var swing = Math.sin(phase) * 3.4 * walk
        var liftY = Math.max(0, Math.cos(phase)) * 2.6 * walk
        var hip = lerpPt(lyingHip, [hipX, 17], up)
        var foot = lerpPt(lyingFoot, [hipX + swing, 28.2 - liftY], up)
        var jnt = [lerp(hip[0], foot[0], 0.5) + bendX * up, lerp(hip[1], foot[1], 0.5)]
        var pts = [[hip[0], hip[1], hipR], [jnt[0], jnt[1], 1.6], [foot[0], foot[1], 1.5]]
        var sock = [[lerp(jnt[0], foot[0], 0.55), lerp(jnt[1], foot[1], 0.55), 1.5], [foot[0], foot[1], 1.5]]
        return { toe: chain([[foot[0] + 0.6, foot[1] + 0.4, 1.15]]), body: chain(pts), sock: chain(sock), color: color, sockColor: sockColor }
    }
    var farHind = leg([16, 26], [23, 28.2], 21, stride + Math.PI, -3, SHADE, DARK, 2.8)
    var farFront = leg([32, 25], [49.3, 27.1], 30, stride, 0.8, SHADE, DARK, 2.2)
    var nearHind = leg([14.5, 25.5], [21, 28.2], 16.5, stride, -3, BODY, DARK, 2.8)
    var nearFront = leg([34, 26.4], [46.1, 28.2], 36, stride + Math.PI, 0.8, BODY, DARK, 2.2)
    function drawLeg(l) { paint(l.body, l.color); paint(l.sock, l.sockColor); paint(l.toe, LIGHT, [DARK]) }
    drawLeg(farHind); drawLeg(farFront)

    // --- Tail: a tapering plume with a cream band and an accent tip. -------------------------------
    var sway = (pose.tail || 0) * 0.04
    function rot(p, o) {
        var c = Math.cos(sway), s = Math.sin(sway), dx = p[0] - o[0], dy = p[1] - o[1]
        return [o[0] + dx * c - dy * s, o[1] + dx * s + dy * c]
    }
    var base = lerpPt([12.5, 27], [14.5, 19], up)
    var p1 = rot(lerpPt([7.6, 26.4], [6.8, 21], up), base)
    var p2 = rot(lerpPt([5.7, 18], [7, 9], up), base)
    var p3 = rot(lerpPt([13, 11], [13.5, 2.8], up), base)
    var tailPts = [], tipPts = [], underside = [], tuft = []
    var N = 16
    for (var n = 0; n <= N; n++) {
        var u = n / N, v = 1 - u
        var bx = v * v * v * base[0] + 3 * v * v * u * p1[0] + 3 * v * u * u * p2[0] + u * u * u * p3[0]
        var by = v * v * v * base[1] + 3 * v * v * u * p1[1] + 3 * v * u * u * p2[1] + u * u * u * p3[1]
        var r = u < 0.56 ? lerp(1.9, 4.65, Math.sin(u / 0.56 * Math.PI / 2)) : lerp(4.65, 0.65, Math.pow((u - 0.56) / 0.44, 1.6))
        tailPts.push([bx, by, r])
        if (u < 0.68) underside.push([bx + 1.4, by + 1, r * 0.83])
        if (u >= 0.68) tuft.push([bx, by, r])
        if (u >= 0.81) tipPts.push([bx, by, r])
    }
    paint(chain(tailPts), TAIL)
    paint(chain(underside), SHADE, [TAIL])
    paint(chain(tuft), LIGHT, [TAIL, SHADE])
    paint(chain(tipPts), TAIL_TIP, [LIGHT])
    // A broad root joins the plume to the haunch.
    paint(torsoShape, BODY)

    // --- Volume: darker belly and haunch under the lit back. ------------------------------
    var belly = [lerpPt(torso[6], torso[5], 0.1), torso[6], torso[7], torso[8], torso[0], [torso[0][0] - 1, torso[0][1] - 2.8], [torso[8][0], torso[8][1] - 2.6], [torso[7][0], torso[7][1] - 2.4], [torso[6][0] - 1, torso[6][1] - 2.8]]
    paint(poly(belly), SHADE, [BODY])


    // --- Near legs after the torso so lying forepaws lie in front of it. ---------------------
    drawLeg(nearHind)
    drawLeg(nearFront)

    // A double scallop picks out the chest ruff in front of the foreleg.
    var bib = mixPts(
        [[29, 21], [35, 18], [39, 23], [40, 27], [37, 26], [37, 29], [33, 27], [32, 29], [30, 26]],
        [[30, 13], [36, 10], [39, 15], [38, 21], [36, 20], [35, 23], [33, 19], [32, 21], [31, 17]])
    paint(poly(bib), LIGHT)
    // A russet crescent and two small cream flecks on the hip.
    var hx = torso[2][0] + 1, hy = torso[2][1] + 5.5
    function coat(pts, ink) {
        paint(poly(pts.map(function (p) {return [p[0] + hx, p[1] + hy]})), ink, [BODY])
    }
    coat([[0, -3], [3, -4], [5, -2], [6, 2], [4, 3], [4, -1], [3, -2]], SHADE)
    coat([[6,-4],[8,-4],[8,-3],[6,-3]], LIGHT)
    coat([[9,-3],[10,-3],[10,-2],[9,-2]], LIGHT)

    // --- Head. Same size lying and standing: it only travels, tilts and turns. ---------------
    var anchor = lerpPt([39, 20.4], [41.8, 13.5], up)
    var tilt = lerp(0.1, -0.05, up) + py * 0.12 - look * 0.1
    var dx = anchor[0] + px * lerp(1.4, 1.0, up) - look * 0.4, dy = anchor[1] + py * 1.0 - look * 1.8
    var ct = Math.cos(tilt), st = Math.sin(tilt)
    function H_(p) { return [dx + p[0] * ct - p[1] * st, dy + p[0] * st + p[1] * ct] }
    function headPoly(pts) { return poly(pts.map(H_)) }
    // Far ear, connecting neck, near ear, then a soft mask with cheek tufts.
    var neck = [torso[4], H_([-5.5, -3]), H_([-3, 4.5]), torso[5]]
    paint(poly(neck), BODY)
    paint(headPoly([[0,-5],[4.3,-10.7],[5,-3],[4,0]]), SHADE)
    paint(headPoly([[2.6,-8.6],[4.3,-10.7],[4.6,-7.2]]), DARK)
    paint(headPoly([[-6,-1],[-8,-10.5],[-5.5,-9.6],[0,-4],[-3,0]]), DARK)
    paint(headPoly([[-6,-1],[-7,-8.2],[-1,-3],[-4,0]]), BODY)
    paint(headPoly([[-5.7,-2],[-6,-6.5],[-3,-3]]), LIGHT)
    paint(headPoly([[-8,2],[-6,-2],[-2,-5],[2,-5],[5,-2],[8,0],[7,3],[2,5.4],[-4,6],[-8,4],[-6,3]]), BODY)
    paint(headPoly([[-8,2],[-5,1],[-2,2],[0,3],[3,1],[7.8,0.5],[7,3],[2,5.4],[-4,6],[-8,4],[-6,3]]), LIGHT)
    paint(headPoly([[-6,0],[-4,0],[-3,1],[-5,1]]), SHADE)
    paint(headPoly([[6.3,-0.7],[8.8,-0.6],[8.6,1.1],[7.2,2.1],[6.3,1]]), EYE)
    // Keep the eye highlight snapped to a full pixel at every angle.
    var gaze = H_([1 + px * 0.7, -0.5 + py * 0.5])
    var gx = Math.round(gaze[0]), gy = Math.round(gaze[1])
    function mark(x, y, ink) { buf[(gy + y + margin) * BW + gx + x + margin] = ink }
    mark(-1,-1,EYE); mark(0,-1,EYE); mark(1,-1,LIGHT)
    mark(-1,0,EYE); mark(0,0,EYE); mark(1,0,EYE)
    mark(0,1,EYE); mark(1,1,EYE)
    return buf
}

function render(pose) {
    return draw(pose, 0)
}

// Bounding box of every painted cell, in sprite coordinates and before the crop.
// Anything outside 0..W-1 / 0..H-1 would be cut off by render().
function measure(pose) {
    var margin = 12, BW = W + 2 * margin
    var full = draw(pose, margin), r = { minX: 1e9, maxX: -1e9, minY: 1e9, maxY: -1e9 }
    for (var i = 0; i < full.length; i++) if (full[i]) {
        var x = i % BW - margin, y = Math.floor(i / BW) - margin
        r.minX = Math.min(r.minX, x); r.maxX = Math.max(r.maxX, x); r.minY = Math.min(r.minY, y); r.maxY = Math.max(r.maxY, y)
    }
    return r
}

if (typeof module !== "undefined") module.exports = { render: render, measure: measure, W: W, H: H }
