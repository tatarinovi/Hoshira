// Координаты захвата в метрах glTF, время в секундах. Применяется после
// обычной позы, до отправки палитры скиннинга. Не меняет локальные ключи.
function naomiGrip(states, file, compose, multiply) {
    "use strict";
    const bones = new Map(file.nodes.map((node, i) => [node.name, states[i]]));
    const arms = [1, -1].map(s => {
        const get = name => bones.get(name + (s === 1 ? ".L" : ".R"));
        const fingers = ["Index", "Middle", "Ring", "Pinky", "Thumb"].map(name =>
            [1, 2, 3].map(i => get(name + ".0" + i)));
        return {s, shoulder: get("Shoulder"), upper: get("UpperArm"), fore: get("Forearm"),
            hand: get("Hand"), cap: get("Bend.UpperArm"), bend: get("Bend.Forearm"), fingers};
    });
    const add = (a, b, k = 1) => a.map((v, i) => v + k*b[i]);
    const sub = (a, b) => add(a, b, -1);
    const dot = (a, b) => a.reduce((r, v, i) => r + v*b[i], 0);
    const unit = a => {
        const n = Math.hypot(...a);
        return a.map(x => x / Math.max(1e-10, n));
    };
    const cross = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
    const point = b => [b.world[12], b.world[13], b.world[14]];
    const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
    const smooth = t => t*t*(3-2*t);
    const inverse = ([x,y,z,w]) => [-x,-y,-z,w];
    const product = ([x,y,z,w], [a,b,c,d]) => [
        w*a+x*d+y*c-z*b, w*b+y*d+z*a-x*c, w*c+z*d+x*b-y*a, w*d-x*a-y*b-z*c
    ];
    function rotation(m) {
        const q = [0, 0, 0, 0], trace = m[0] + m[5] + m[10];
        if (trace > 0) return unit([m[6]-m[9], m[8]-m[2], m[1]-m[4], 1+trace]);
        const i = m[0] > m[5] ? (m[0] > m[10] ? 0 : 2) : (m[5] > m[10] ? 1 : 2);
        const j = (i+1)%3, k = (i+2)%3;
        q[i] = 1 + 2*m[5*i] - trace;
        q[j] = m[4*i+j] + m[4*j+i];
        q[k] = m[4*i+k] + m[4*k+i];
        q[3] = m[4*j+k] - m[4*k+j];
        return unit(q);
    }
    function mix(a, b, t) {
        const k = dot(a,b) < 0 ? -t : t;
        return unit(a.map((x, i) => x*(1-t) + b[i]*k));
    }
    // Локальная Y идёт вдоль кости, X задаёт разворот предплечья и ладони.
    function aim(direction, twist) {
        const y = unit(direction), z = unit(cross([y[1], -y[0], twist], y));
        return rotation([...cross(y,z), 0, ...y, 0, ...z, 0]);
    }
    const transform = {scale: [1,1,1]};
    function pose(bone, translation, rotation) {
        transform.local = bone.world;
        transform.translation = translation;
        transform.rotation = rotation;
        compose(transform);
        multiply(bone.world, bone.inverse, bone.final);
    }
    function tip(bone, length) {
        const m = bone.world;
        return add(point(bone), [m[4],m[5],m[6]], length);
    }

    let phase = 0, x = 0, y = 0;
    function reach({s, shoulder, upper, fore, hand, cap, bend, fingers}, t) {
        // Приподнимаем ключицу. Локти расходятся наружу, кисти сходятся
        // над макушкой. Оставляем запас до полного разгибания руки.
        const root = point(shoulder);
        const a = Math.hypot(...fore.translation), b = Math.hypot(...hand.translation);
        const angle = s * (.13 + Math.max(0, y-.25));
        const lift = [0, 0, Math.sin(angle/2), Math.cos(angle/2)];
        const collar = rotation(shoulder.world);
        const raised = product(lift, collar);
        const span = Math.hypot(...upper.translation);
        const [i,j,k,w] = raised;
        const origin = add(root, [2*(i*j-k*w), 1-2*(i*i+k*k), 2*(j*k+i*w)], span);
        const d = sub([x+s*.063, y-.093, .088], origin);
        const length = clamp(Math.hypot(...d), Math.abs(a-b)+.008, a+b-.007);
        const axis = unit(d);
        const pole = [s, -.08, -.63];
        const side = unit(add(pole, axis, -dot(pole, axis)));
        const along = (a*a-b*b+length*length)/(2*length);
        const height = Math.sqrt(Math.max(0, a*a-along*along));
        const elbow = add(add(origin, axis, along), side, height);
        const wrist = add(origin, axis, length);

        // Промежуточный разворот позволяет обвести голову с обеих сторон.
        function arc(bone, middle, goal) {
            const from = rotation(bone.world);
            const to = mix(mix(from, middle, t), mix(middle, goal, t), t);
            const delta = product(to, inverse(from));
            return {to, delta};
        }
        const u = arc(upper, aim([s,.03,.68], s*.46), aim(sub(elbow, origin), s*.55));
        const f = arc(fore, aim([s,.82,1.25], s*.32), aim(sub(wrist, elbow), -s*.08));
        const h = arc(hand, aim([s,.56,1.2], s*.38), aim([-s*.36,1,-.05], -s*.03));
        const clavicle = mix(collar, raised, t);
        const shoulderDelta = product(clavicle, inverse(collar));
        pose(shoulder, root, clavicle);
        const socket = tip(shoulder, span);
        pose(upper, socket, u.to);
        pose(cap, socket, product(mix(shoulderDelta, u.delta, .5), rotation(cap.world)));
        const hinge = tip(upper, a);
        pose(fore, hinge, f.to);
        pose(bend, hinge, product(mix(u.delta, f.delta, .5), rotation(bend.world)));
        pose(hand, tip(fore, b), h.to);

        // Последними смыкаются пальцы. Большой палец идёт навстречу остальным.
        const grasp = smooth(clamp((t-.58)/.42, 0, 1));
        fingers.forEach((finger, n) => {
            let parent = hand;
            finger.forEach((bone, index) => {
                const curl = [-.78, -.87, -.96, -1.02, .26][n] * [.78, 1, .73][index] * grasp;
                multiply(parent.world, bone.local, bone.world);
                pose(bone, point(bone), product(rotation(bone.world), [Math.sin(curl/2),0,0,Math.cos(curl/2)]));
                parent = bone;
            });
        });
    }

    function adjust(targetX, targetY, dt) {
        const held = Number.isFinite(targetX) && Number.isFinite(targetY);
        if (!held && !phase) return;
        const step = Number.isFinite(dt) ? clamp(dt, 0, .1) : 0;
        if (held) {
            const gain = phase ? 1 - Math.exp(-22*step) : 1;
            x += (clamp(targetX, -.1, .1) - x)*gain;
            y += (clamp(targetY, .17, .27) - y)*gain;
        }
        phase = clamp(phase + step * (held ? 2.4 : -2.1), 0, 1);
        if (phase) for (const arm of arms) reach(arm, smooth(phase));
    }
    // Корректор объёма плеча уже есть в GLB. Накладываем его на веса
    // текущего клипа до вычисления морфов, не меняя сами ключи.
    const skin = file.nodes.find(node => node.name === "Skin.CrownToFeet");
    const names = skin && file.meshes[skin.mesh].extras?.targetNames;
    const lifts = ["ShoulderLift.L", "ShoulderLift.R"].map(key => names?.indexOf(key)).filter(i => i >= 0);
    function overlay() {
        if (!phase || !lifts.length) return;
        const weights = bones.get(skin.name).weights;
        const t = smooth(clamp((phase - .10)/.57, 0, 1));
        for (const i of lifts) weights[i] += (1-weights[i])*t;
    }
    return {adjust, overlay, get active() { return phase > 0; }};
}

if (typeof module !== "undefined" && module.exports)
    module.exports = naomiGrip;
