pragma ComponentBehavior: Bound
import QtQuick

// Все расстояния в логических пикселях выбранного экрана. Маршрут временный,
// он не меняет сохранённый выход и сторону приземления CarryGesture.
Item {
    id: trip
    required property var space
    required property real home
    required property real size
    required property bool enabled3D
    required property bool engaged
    required property bool headphones
    required property bool onLeft
    readonly property real px: size / 2.01
    property int sequence: 0
    property var goal: null
    property real frame: 0
    property real breath: 0
    property bool returning: false
    property bool wearing: false
    readonly property bool active: !!goal
    readonly property bool dock: goal?.clip === "Dock.Rest"
    readonly property bool windowPose: goal?.clip === "Edge.Lean"
    readonly property real end: dock ? 360 : windowPose ? 210 : 240
    readonly property real support: windowPose ? ease(Math.min(frame - 10, 196 - frame) / 46)
        : dock ? ease((frame - 20) / 146) : ease(Math.min(frame - 10, 235 - frame) / 58)
    // Координаты Root.x через 10 кадров из Dock.Rest (30 Гц).
    readonly property var path: [0,.001,.048,.101,.162,.244,.382,.569,.801,1.056,1.319,
        1.584,1.844,2.088,2.295,2.475,2.584,2.619]
    readonly property real walk: {
        const t = Math.min(frame / 10, path.length - 1);
        const i = Math.floor(t);
        return path[i] + (t - i) * ((path[i + 1] ?? path[i]) - path[i]);
    }
    readonly property real lie: dock ? ease((frame - 198) / 38) : 0
    readonly property real anchor: dock ? walk - .409 * lie : 0
    readonly property real center: !goal ? home : dock
        ? home + (goal.x + goal.sign * .409 * px - home) * walk / 2.619 - goal.sign * .409 * px * lie
        : home + (goal.x - home) * support
    readonly property real lift: goal ? goal.lift * support : 0
    readonly property real cut: windowPose ? support * (size / 2 + .08 * px) : 0
    readonly property var sample: !goal ? null : ({
        clip: breath > 0 ? "Dock.Breathe" : goal.clip, state: "idle", blendMs: 320,
        elapsedMs: breath > 0 ? breath : frame / .03, anchor, sign: goal.sign, cut: cut / size
    })

    function ease(t: real): real {
        const x = Math.max(0, Math.min(t, 1));
        return x*x*(3 - 2*x);
    }
    function target(clip: string): var {
        const s = space.screens?.[0];
        if (!s || space.blocked || space.fullscreen || space.overview) return null;
        if (clip === "Edge.Back")
            return {clip, x: onLeft ? .275*px : s.width - .275*px, lift: 0, sign: onLeft ? -1 : 1};
        const box = clip === "Dock.Rest" ? space.dock : space.window;
        if (!box) return null;
        const top = box.y - s.y, x = box.x - s.x;
        if (clip === "Edge.Lean") {
            const a = Math.max(0, x) + .36*px, b = Math.min(s.width, x + box.width) - .36*px;
            if (a > b || top < size*.5 || top > s.height - size*.5) return null;
            return {clip, id: space.windowId, sign: 1, x: Math.max(a, Math.min(b, home)),
                lift: s.height - size / 2 - .08 * px - top};
        }
        // Габариты лежащей фигуры в Studio [1.20, 3.22] м.
        const mid = x + box.width/2;
        if (box.width < 2.02*px || mid < 1.01*px || mid + 1.01*px > s.width
            || top < 1.82*px || top >= s.height || Math.abs(mid-home) < 1.4*px) return null;
        for (const r of [space.window, space.island, ...space.panels]) {
            if (r && r.y < box.y && r.y + r.height > box.y - 1.82*px
                && r.x - s.x < Math.max(home + .3*px, mid + 1.01*px)
                && r.x + r.width - s.x > Math.min(home - .3*px, mid - 1.01*px)) return null;
        }
        return {clip, sign: mid > home ? 1 : -1, x: mid, lift: s.height - .04*px - top};
    }
    function begin(): void {
        if (active || engaged || !enabled3D) return;
        const options = ["Edge.Back", "Dock.Rest", "Edge.Lean"];
        for (let i = 0; i < options.length; ++i) {
            const candidate = target(options[sequence++ % options.length]);
            if (!candidate) continue;
            wearing = headphones;
            returning = false;
            frame = breath = 0;
            goal = candidate;
            return;
        }
    }
    function advance(seconds: real): void {
        if (!goal) return;
        if (returning) {
            breath = 0;
            frame = Math.max(0, frame - seconds * 60);
            if (!frame) goal = null;
        } else if (dock && frame >= end) {
            breath += seconds * 1000;
            if (breath >= 16000) returning = true;
        } else {
            frame = Math.min(end, frame + seconds * 30);
            if (!dock && frame >= end) goal = null;
        }
    }
    onSpaceChanged: {
        if (!goal) return;
        const next = target(goal.clip);
        if (!next || next.id !== goal.id || Math.abs(next.x - goal.x) > 1 || Math.abs(next.lift - goal.lift) > 1)
            returning = true;
    }
    onHeadphonesChanged: if (active && wearing !== headphones) returning = true
    onEngagedChanged: if (engaged && active) returning = true
    onEnabled3DChanged: if (!enabled3D) goal = null
    Timer {
        interval: 35000
        repeat: true
        running: trip.enabled3D && !trip.engaged && !trip.active && !trip.space.blocked
        onTriggered: trip.begin()
    }
    FrameAnimation {
        running: trip.active
        onTriggered: trip.advance(Math.min(frameTime, .08))
    }
}
