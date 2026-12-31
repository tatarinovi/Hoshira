// Dock.Rest записан в обуви. Босиком ладонь и подошва принимают вес
// в разные моменты. Индексы кадров, как в recline.py, начинаются с нуля.
function barefootSupport(states, file, compose, multiply) {
    "use strict";
    const legs = ["L", "R"].map(side =>
        ["UpperLeg", "Shin", "AnkleFoot", "Toe", "Bend.Shin"].map(name =>
            states[file.nodes.findIndex(n => n.name === name + "." + side)]));
    const basis = new Float32Array(16), previous = new Float32Array(16);
    const transform = {translation: [0, 0, 0], scale: [1, 1, 1], local: basis};

    function smooth(t) {
        const x = Math.min(1, Math.max(0, t));
        return x * x * (3 - 2 * x);
    }
    // К моменту опоры на ладонь общая поправка высоты тела уже снята.
    const landing = idx => 1 - smooth((idx - 218) / 9);

    const position = ({world}) => [world[12], world[13], world[14]];
    const dot = (a, b) => a[0]*b[0] + a[1]*b[1] + a[2]*b[2];
    const add = (a, b, k = 1) => a.map((x, i) => x + k*b[i]);
    const sub = (a, b) => add(a, b, -1);
    function unit(v) {
        const length = Math.hypot(...v);
        return length > 1e-8 ? v.map(x => x / length) : null;
    }
    function aim(from, to) {
        const a = unit(from), b = unit(to);
        if (!a || !b) return null;
        return unit([a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2],
            a[0]*b[1] - a[1]*b[0], 1 + dot(a, b)]);
    }
    function turn(bone, rotation, pivot) {
        transform.rotation = rotation;
        compose(transform);
        previous.set(bone.world);
        multiply(basis, previous, bone.world);
        bone.world.set(pivot, 12);
    }

    function solve(leg, offset) {
        const [thigh, shin, foot, toe, bend] = leg;
        if (!thigh || !shin || !foot || !toe || !bend) return;
        const hip = position(thigh), knee = position(shin), ankle = position(foot);
        const target = [ankle[0], ankle[1] - offset, ankle[2]];
        const a = sub(knee, hip), b = sub(ankle, knee), d = sub(target, hip);
        const axis = unit(d);
        if (!axis) return;

        // Пересечение сфер вокруг бедра и новой цели стопы. Для недостижимой
        // цели или прямой ноги сохраняем исходную позу без растяжения костей.
        const along = (dot(a, a) - dot(b, b) + dot(d, d)) / (2 * Math.hypot(...d));
        const radius2 = dot(a, a) - along * along;
        const pole = unit(add(a, axis, -dot(a, axis)));
        if (!(radius2 > 0) || !pole) return;
        const next = add(add(hip, axis, along), pole, Math.sqrt(radius2));
        const upper = aim(a, sub(next, hip)), lower = aim(b, sub(target, next));
        if (!upper || !lower) return;
        const middle = unit(add(upper, lower));
        if (!middle) return;

        // Сохраняем ориентацию подошвы. Меняются только мировые матрицы
        // этого кадра и палитра скиннинга, исходные ключи остаются прежними.
        turn(thigh, upper, hip);
        turn(shin, lower, next);
        turn(bend, middle, next);
        foot.world.set(target, 12);
        multiply(foot.world, toe.local, toe.world);
        for (const bone of leg) multiply(bone.world, bone.inverse, bone.final);
    }

    function adjust(idx) {
        if (!(idx > 218 && idx < 264)) return;
        // Компенсация подошвы 31 мм уходит после разгрузки левой ноги.
        const offset = .031 * (1 - smooth((idx - 241) / 23) - landing(idx));
        for (const leg of legs) solve(leg, offset);
    }
    return {landing, adjust};
}

if (typeof module !== "undefined" && module.exports)
    module.exports = barefootSupport;
