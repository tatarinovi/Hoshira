import QtQuick

// Скорость курсора в высотах фигуры за секунду. Короткий фильтр
// сглаживает пачки событий, маятник реагирует на изменение скорости.
QtObject {
    property real speed: 0
    property real angle: 0
    property real rate: 0
    readonly property real value: Math.tanh(angle)

    function reset(): void {
        speed = angle = rate = 0;
    }

    function advance(distance: real, dt: real, landing: bool): void {
        if (!(dt > 0)) return;
        const v = landing ? 0 : distance / dt;
        const k = 22, d = landing ? 8 : 4.2, w = 11;
        const f = Math.sqrt(w*w - d*d);
        // Точное решение на интервале постоянной входной скорости.
        // speed' = k(v-speed), angle'' + 2d angle' + w² angle = -2.8 speed'.
        const a = -2.8 * k * (v-speed) / (k*k - 2*d*k + w*w);
        const x = angle - a, u = rate + k*a;
        const decay = Math.exp(-d*dt), filter = Math.exp(-k*dt);
        const c = Math.cos(f*dt), s = Math.sin(f*dt)/f;
        speed = v + (speed-v)*filter;
        angle = decay * (x*c + (u+d*x)*s) + a*filter;
        rate = decay * (u*c - (d*u+w*w*x)*s) - k*a*filter;
        if (v === 0 && Math.abs(angle) + Math.abs(rate) + Math.abs(speed) < .0001) reset();
    }
}
