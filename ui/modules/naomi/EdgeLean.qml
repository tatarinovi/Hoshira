pragma ComponentBehavior: Bound
import QtQuick

// Все расстояния позы заданы на холсте 420 × 1044. Геометрия рабочего
// стола приходит в логических пикселях относительно выбранного выхода.
QtObject {
    required property HeadStroke stroke
    required property bool animated
    required property bool iris
    required property bool occupied
    property rect bounds
    property size output
    property rect focus
    property bool addressed: false
    property bool blocked: false
    property bool moving: false
    readonly property real duration: 2
    readonly property int edge: {
        if (!animated || bounds.height <= 0 || bounds.width <= 0 || output.width < 2 * bounds.width
                || bounds.y < 0 || bounds.y + bounds.height > output.height
                || bounds.x < 0 || bounds.x + bounds.width > output.width) return 0;
        if (bounds.x <= 1) return 1;
        if (output.width - bounds.x - bounds.width <= 1) return -1;
        return 0;
    }
    property int side: 0
    property real elapsed: 0
    property real hold: 0
    property real idle: 0
    property real quiet: 0
    property real nextTry: 50 + 30 * Math.random()
    property bool interrupted: false
    property real attention: 0
    property real pitch: 0
    property real trailingContact: 0
    readonly property bool active: side !== 0
    // Перенос веса начинается ещё в шаге. Таз ведёт, затем плечи
    // мягко догоняют его. Шея и затылок остаются на оси плеч.
    readonly property real turn: stroke.ease(0, 1.55, elapsed)
    readonly property real contact: stroke.ease(.29, 1.73, elapsed)
    readonly property real relax: stroke.ease(.84, duration, elapsed)
    readonly property real shoulder: contact * (iris ? 156 : 165)
    readonly property real headX: -side * (shoulder - contact * (6 + 4 * attention))
    readonly property real hip: stroke.ease(.20, 1.47, elapsed) * (iris ? 124 : 122)
        - relax * (iris ? 6 : 14)
    readonly property real ribX: -side * (shoulder - 14 * contact)
    readonly property real waistX: (ribX + hipX) / 2
    readonly property real hipX: -side * hip
    readonly property real legX: -side * (iris ? 89 : 93) * contact
    readonly property real wave: idle * Math.PI / 4
    readonly property real breath: .86 * Math.sin(2 * wave - .18) + .14 * Math.sin(4 * wave)
    // Взгляд и голова опережают плечи. Концы волос продолжают
    // двигаться после контакта и отстают в другую сторону на выходе.
    readonly property real headTurn: side * 3 * stroke.ease(0, 1.36, elapsed)
        * (1 - .51 * stroke.ease(0, 1, attention))
    readonly property real drift: side * (contact - trailingContact)
    readonly property bool available: edge !== 0 && !moving && !blocked && !occupied
        && !addressed && stroke.intensity < .01 && !stroke.inside
    readonly property real targetPitch: {
        if (focus.width <= 0 || focus.height <= 0) return -.026;
        const x = bounds.x + bounds.width / 2 + headX * bounds.height / 1044;
        const y = bounds.y + bounds.height * .13;
        const dx = Math.max(bounds.height * .45, side * (focus.x + focus.width / 2 - x));
        return Math.max(-.135, Math.min(.11, .18 * Math.atan2(focus.y + focus.height / 2 - y, dx)));
    }
    // Ручной запуск QA обходит только случайный выбор и задержку.
    function begin(seconds: real): bool {
        if (active || !available || !(seconds > 0) || !Number.isFinite(seconds)) return false;
        side = edge;
        hold = seconds;
        quiet = 0;
        return true;
    }
    function reset(): void {
        elapsed = hold = idle = quiet = pitch = attention = trailingContact = 0;
        side = 0;
        interrupted = false;
        nextTry = 50 + 30 * Math.random();
    }
    onAnimatedChanged: if (!animated) reset()
    function advance(dt: real): void {
        if (!active) {
            quiet = available ? quiet + dt : 0;
            if (quiet >= nextTry) {
                quiet = 0;
                nextTry = 50 + 30 * Math.random();
                if (Math.random() < .20) begin(14 + 16 * Math.random());
            }
            return;
        }
        // Ручной жест забирает управление, но не обрывает профиль за кадр.
        if (moving || side !== edge) {
            interrupted = true;
            hold = 0;
        }
        // Для надевания наушников нужны обе руки фронтального рига.
        if (occupied) hold = 0;
        if (hold === 0) {
            elapsed = Math.max(0, elapsed - dt * (interrupted ? 6 : 1));
            if (elapsed === 0) { reset(); return; }
        } else if (elapsed < duration) {
            elapsed = Math.min(duration, elapsed + dt);
        } else {
            hold = hold <= dt + 1e-8 ? 0 : hold - dt;
        }
        if (relax > 0) idle = (idle + dt) % 8;
        trailingContact = stroke.follow(trailingContact, contact, dt, .12);
        const attending = addressed ? 1 : stroke.ease(.025, .36, stroke.intensity);
        attention = stroke.follow(attention, attending, dt, .32);
        pitch = stroke.follow(pitch, (1 - attention) * targetPitch, dt, .34);
    }
    // Сначала переставляем ближнюю стопу, затем делаем шаг дальней.
    // X меняется только над полом. При выходе опоры меняются в обратном порядке.
    function foot(near: bool): vector4d {
        const t = near ? stroke.ease(.15, .63, elapsed) : stroke.ease(.63, 1.55, elapsed);
        const lift = 4 * t * (1 - t);
        const start = 210 - 2 * side + (near ? -54 : 54);
        const x = near ? (iris ? 121 : 117) : (iris ? 86 : 81);
        return Qt.vector4d(start + (x - start) * t, (near ? 16 : 31) * lift,
            near ? 0 : (iris ? 74 : 88) * relax + 21 * lift,
            near ? .05 * lift : .12 * lift * (1 - t) + .21 * relax);
    }
}
