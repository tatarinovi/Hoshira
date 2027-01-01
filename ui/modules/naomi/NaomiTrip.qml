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
    property real clock: 0
    property int strides: 0
    property string leg: "out"
    property real pivot: 0
    property real headsetTime: 0
    readonly property bool fitting: leg === "turn" && pivot >= 180 && headsetTime > 0
    property real departure: 0
    property real altitude: 0
    readonly property bool turning: leg === "turn" || leg === "finish"
    readonly property int repeats: Math.min(strides, Math.max(0, Math.floor((clock - 73) / 36)))
    readonly property real frame: Math.max(0, clock - repeats * 36)
    property real breath: 0
    property bool returning: false
    property bool wearing: false
    property real fade: 0
    property point released
    readonly property bool active: !!goal || fade > 0
    // Пользовательский жест сразу получает риг. Возвращаем проекцию за
    // время смешивания поз, не заставляя чат или поглаживание ждать похода.
    function interrupt(grab: bool): void {
        if (!active) return;
        released = Qt.point(center, lift);
        settle.stop();
        goal = null;
        fade = grab ? 0 : 1;
        if (!grab) settle.start();
    }
    NumberAnimation {
        id: settle
        target: trip
        property: "fade"
        to: 0
        duration: 600
        easing.type: Easing.InOutCubic
    }
    readonly property bool dock: goal?.clip === "Dock.Rest"
    readonly property bool windowPose: goal?.clip === "Edge.Lean"
    readonly property real end: dock ? 360 : windowPose ? 210 : 240
    readonly property real support: windowPose ? ease(Math.min(frame - 10, 196 - frame) / 46)
        : dock ? ease((clock - 20) / (146 + strides * 36)) : ease(Math.min(frame - 15, 231 - frame) / 50)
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
    // Полный цикл ног между кадрами 73 и 109 проходит ещё 95 см.
    readonly property real progress: (walk + repeats * .95) / (2.619 + strides * .95)
    readonly property real center: !goal ? home + (released.x - home) * fade : !dock ? home + (goal.x - home) * support
        : leg === "out" ? home + (goal.x + goal.sign * .409 * px - home) * progress - goal.sign * .409 * px * lie
        : leg === "turn" ? departure : departure + (home - departure) * progress
    readonly property real lift: !goal ? released.y * fade : leg === "out" ? goal.lift * support
        : leg === "turn" ? altitude : altitude * (1 - support)
    readonly property real cut: windowPose ? support * (size / 2 + .08 * px) : 0
    readonly property int direction: (goal?.sign ?? 1) * (leg === "home" || leg === "finish" ? -1 : 1)
    // Разворачиваем модель в пространстве, сохраняя сторону пробора и аксессуаров.
    readonly property real yaw: direction > 0 ? 0 : turning ? 180 * (1 - ease((pivot - 99) / 58))
        : dock ? 180 * ease((frame - 7) / 40) : -180 * ease(Math.min(frame - 9, 236 - frame) / 58)
    readonly property bool wall: goal?.clip === "Edge.Back"
    readonly property var sample: !goal || fitting ? null : ({
        clip: turning ? "Turn.90" : breath > 0 ? "Dock.Breathe" : goal.clip,
        state: "idle", blendMs: 320, yaw,
        wall: wall ? {distance: (goal.x - home) / px, progress: support} : null,
        elapsedMs: turning ? pivot / .03 : breath > 0 ? breath : frame / .03,
        anchor: turning ? 0 : anchor, cut: cut / size
    })

    // Проекции центра лица по ключам Head, от стойки до опоры на затылок.
    readonly property real sit: dock ? ease((frame - 194) / 46) : 0
    readonly property real headX: dock ? direction * px * (-.91 * sit + .409 * lie - .18 * ease((frame - 250)/60))
        : goal?.clip === "Edge.Back" ? direction * px * .132 * support : 0
    readonly property real headY: px * (.31 * ease((frame-190)/20) + .82 * ease((frame-210)/26)
        + .24 * ease((frame-270)/52)) * Number(dock)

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
            headsetTime = 0;
            leg = "out";
            clock = breath = 0;
            strides = candidate.clip === "Dock.Rest"
                ? extraSteps(Math.abs(candidate.x-home) / px + .409) : 0;
            goal = candidate;
            return;
        }
    }
    function extraSteps(metres: real): int {
        return Math.max(0, Math.round((metres - 2.619) / .95));
    }
    function advance(seconds: real): void {
        if (!goal) return;
        if (turning) {
            pivot = Math.min(180, pivot + seconds * 54);
            if (pivot < 180) return;
            if (leg === "finish") { goal = null; return; }
            // Руки свободны уже здесь. На 5,2 с отдаём управление штатному
            // автомату Headset, включая небольшой запас на смешивание.
            if (fitting) {
                headsetTime = Math.max(0, headsetTime - seconds);
                if (headsetTime > 0) return;
            }
            clock = 0;
            strides = extraSteps(Math.abs(departure - home) / px);
            leg = "home";
        } else if (leg === "home") {
            clock = Math.min(193 + strides * 36, clock + seconds * 39);
            if (frame >= 193) { leg = "finish"; pivot = 90; }
        } else if (returning) {
            breath = 0;
            if (!dock || frame < 193) {
                clock = Math.max(0, clock - seconds * 60);
                if (!clock) goal = null;
                return;
            }
            // Сначала снять вес с опоры, потом развернуться через Turn.90.
            clock = Math.max(193 + 36 * strides, clock - seconds * 54);
            if (frame <= 193) {
                departure = center;
                altitude = lift;
                leg = "turn";
                pivot = 90;
            }
        } else if (dock && frame >= end) {
            breath += seconds * 1000;
            if (breath >= 16000) returning = true;
        } else {
            clock = Math.min(end + strides * 36, clock + seconds * 30);
            if (!dock && frame >= end) goal = null;
        }
    }
    onSpaceChanged: {
        if (!goal) return;
        const next = target(goal.clip);
        if (!next || next.id !== goal.id || Math.abs(next.x - goal.x) > 1 || Math.abs(next.lift - goal.lift) > 1)
            returning = true;
    }
    onHeadphonesChanged: {
        if (goal) {
            returning = true;
            headsetTime = wearing !== headphones || fitting ? 5.6 : 0;
        }
        pause.restart();
    }
    Timer { id: pause; interval: 5500 }
    onEngagedChanged: if (engaged && active) returning = true
    onEnabled3DChanged: if (!enabled3D) interrupt(true)
    Timer {
        interval: 35000
        repeat: true
        running: trip.enabled3D && !pause.running && !trip.engaged && !trip.active && !trip.space.blocked
        onTriggered: trip.begin()
    }
    FrameAnimation {
        running: !!trip.goal
        onTriggered: trip.advance(Math.min(frameTime, .08))
    }
}
