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

    function solve(leg, target, forward, cap) {
        const [thigh, shin, foot, toe, bend] = leg;
        if (!thigh || !shin || !foot || !toe || !bend) return;
        const hip = position(thigh), knee = position(shin), ankle = position(foot);
        const a = sub(knee, hip), b = sub(ankle, knee), d = sub(target, hip);
        const axis = unit(d);
        if (!axis) return;

        // Пересечение сфер вокруг бедра и новой цели стопы. Для недостижимой
        // цели или прямой ноги сохраняем исходную позу без растяжения костей.
        const along = (dot(a, a) - dot(b, b) + dot(d, d)) / (2 * Math.hypot(...d));
        const radius2 = dot(a, a) - along * along;
        const guide = forward ?? a;
        const pole = unit(add(guide, axis, -dot(guide, axis)));
        if (!(radius2 > 0) || !pole) return;
        const next = add(add(hip, axis, along), pole, Math.sqrt(radius2));
        const upper = aim(a, sub(next, hip)), lower = aim(b, sub(target, next));
        if (!upper || !lower) return;
        const middle = unit(add(upper, lower));
        if (!middle) return;

        // Сохраняем ориентацию подошвы. Меняются только мировые матрицы
        // этого кадра и палитра скиннинга, исходные ключи остаются прежними.
        turn(thigh, upper, hip);
        if (cap) {
            turn(cap, unit(add(upper, [0,0,0,1])), hip);
            multiply(cap.world, cap.inverse, cap.final);
        }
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
        for (const leg of legs) {
            if (leg[2]) solve(leg, add(position(leg[2]), [0,-offset,0]));
        }
    }
    const caps = ["L","R"].map(side => states[file.nodes.findIndex(n => n.name === "Bend.UpperLeg." + side)]);

    // Edge.Back поворачивается вокруг середины лодыжек на месте.
    // Переносим стопы по очереди, начиная с ближней к стене.
    // Отсчёт ключей соответствует motion/library.py, обратный шаг короче.
    function wallStep(frame, wall, yaw) {
        if (!wall || frame <= 9 || frame >= 236 || (frame >= 67 && frame <= 179)) return 0;
        const {distance, progress} = wall;
        const sign = Math.sign(distance);
        const angle = yaw * Math.PI / 180, c = Math.cos(angle), s = Math.sin(angle);
        const phase = frame < 67 ? (frame - 15)/25 : frame < 207 ? 1 + (207-frame)/25 : (231-frame)/24;
        const turnPhase = smooth(Math.min(frame-9,236-frame)/58) * Math.PI/2;
        const forward = [-Math.sin(turnPhase), 0, Math.cos(turnPhase)];
        let drop = 0;
        const steps = legs.map((leg, i) => {
            const [thigh, shin, foot] = leg;
            const side = i ? -1 : 1;
            const step = smooth(phase - Number(side !== sign));
            const baked = smooth(phase - Number(side === 1));
            const x = side * .078 * (1-step) + distance * (step-progress);
            const z = sign * side * .078 * step;
            // Проекция относительно той же оси, что и поворот в desktopPose.
            const target = [c*x + s*z, -1.405 + .047 * Math.sin(Math.PI*step), c*z - s*x - .059];
            const hip = position(thigh), knee = position(shin);
            const reach = Math.hypot(...sub(hip,knee)) + Math.hypot(...sub(knee,position(foot)));
            const lateral = (target[0]-hip[0])**2 + (target[2]-hip[2])**2;
            // При широкой постановке слегка опустить таз, не растягивая голени.
            drop = Math.max(drop, hip[1] - target[1] - Math.sqrt(Math.max(0,reach**2-lateral-.001)));
            return {leg, cap:caps[i], target, twist: angle + (baked-sign*step)*Math.PI/2};
        });
        for (const {leg, cap, target, twist} of steps) {
            target[1] += drop;
            const foot = leg[2];
            turn(foot, [0, Math.sin(twist/2), 0, Math.cos(twist/2)], position(foot));
            solve(leg, target, forward, cap);
        }
        return drop;
    }
    return {landing, adjust, wallStep};
}

if (typeof module !== "undefined" && module.exports)
    module.exports = barefootSupport;
