"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const naomiGrip = require("./grip.js");

// Те же операции над матрицами, что в движке Studio.
const viewer = fs.readFileSync(__dirname + "/../../master/runtime/viewer.py", "utf8");
const ops = {};
for (const name of ["compose", "multiply"]) {
    const start = viewer.indexOf("function " + name + "(");
    assert.ok(start >= 0);
    vm.runInNewContext(viewer.slice(start, viewer.indexOf("\n}", start) + 2), ops);
}

const nodes = [], states = [], bones = {};
const file = {nodes, meshes: [{extras: {targetNames: ["JawOpen", "ShoulderLift.L", "ShoulderLift.R"]}}]};
function add(name, parent, translation, angle = 0) {
    const matrix = () => new Float32Array(16);
    const bone = {parent, translation, scale: [1,1,1], local: matrix(), world: matrix(),
        rotation: [0,0,Math.sin(angle/2),Math.cos(angle/2)], final: matrix(), inverse: matrix()};
    bone.inverse.set([1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1]);
    ops.compose(bone);
    nodes.push({name});
    states.push(bone);
    bones[name] = bone;
    return bone;
}

// Длины сегментов взяты из Wardrobe.glb. Тест не требует поставки гардероба.
for (const s of [1,-1]) {
    const side = s > 0 ? ".L" : ".R";
    const shoulder = add("Shoulder"+side, null, [s*.024,-.216,-.02], -s*1.65);
    const upper = add("UpperArm"+side, shoulder, [0,.0958,0], -s*1.09);
    add("Bend.UpperArm"+side, shoulder, upper.translation);
    const fore = add("Forearm"+side, upper, [0,.1854,0], -s*.16);
    add("Bend.Forearm"+side, upper, fore.translation);
    const hand = add("Hand"+side, fore, [0,.2337,0], -s*.12);
    for (const finger of ["Thumb", "Index", "Middle", "Ring", "Pinky"]) {
        let parent = hand;
        for (const [j, length] of [.096,.030,.018].entries())
            parent = add(finger+".0"+(j+1)+side, parent, [0,length,0]);
    }
}
const skin = add("Skin.CrownToFeet", null, [0,0,0]);
nodes.at(-1).mesh = 0;
const grip = naomiGrip(states, file, ops.compose, ops.multiply);
const point = b => b.world.slice(12,15);
const distance = (a,b) => Math.hypot(...a.map((v,i) => v-b[i]));
const local = states.map(b => b.local.slice());
function frame(x, y, dt) {
    skin.weights = [.25,0,0];
    grip.overlay();
    assert.equal(skin.weights[0], .25);
    for (const bone of states) {
        if (bone.parent) ops.multiply(bone.parent.world, bone.local, bone.world);
        else bone.world.set(bone.local);
        bone.final.set(bone.world);
    }
    grip.adjust(x, y, dt);
    states.forEach((bone, i) => {
        assert.deepEqual(bone.local, local[i]);
        assert.ok(bone.world.every((v, j) => v === bone.final[j]));
        assert.ok(bone.world.every(Number.isFinite));
        if (bone.parent) {
            const length = distance(point(bone), point(bone.parent));
            assert.ok(Math.abs(length - Math.hypot(...bone.translation)) < 1e-6, nodes[i].name);
        }
    });
}

frame(null, null, 0);
const rest = states.map(b => b.world.slice());
for (const fps of [30, 60, 120]) {
    let last = point(bones["Hand.L"]);
    for (let i = 0; i < fps; ++i) {
        frame(0, .23, 1/fps);
        const hand = point(bones["Hand.L"]);
        assert.ok(distance(last, hand) < 7/fps);
        last = hand;
    }
    assert.ok(grip.active);
    assert.deepEqual(skin.weights, [.25,1,1]);
    for (const [side, s] of [["L",1],["R",-1]]) {
        const wrist = point(bones["Hand."+side]);
        assert.ok(distance(wrist, [s*.063,.137,.088]) < 1e-6);
        assert.ok(s*point(bones["Forearm."+side])[0] > s*wrist[0]);
        assert.ok(point(bones["Index.03."+side])[1] > .20);
    }
    // Смена цели на лету, быстрый перехват и окончательное отпускание.
    frame(.05, .261, 1/fps);
    assert.ok(point(bones["Hand.L"])[0] > last[0]);
    frame(null, null, 1/fps);
    frame(-10, 10, 1/fps);
    for (let i = 0; i < fps; ++i) frame(null, null, 1/fps);
    assert.ok(!grip.active);
    assert.deepEqual(skin.weights, [.25,0,0]);
    assert.deepEqual(states.map(b => b.world), rest);
}
