"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const barefootSupport = require("./barefoot.js");

// Используем те же операции с матрицами, что и автономная сборка.
const viewer = fs.readFileSync(__dirname + "/../../master/runtime/viewer.py", "utf8");
const ops = {};
for (const name of ["compose", "multiply"]) {
    const start = viewer.indexOf("function " + name + "(");
    assert.ok(start >= 0);
    vm.runInNewContext(viewer.slice(start, viewer.indexOf("\n}", start) + 2), ops);
}

function matrix(x = 0, y = 0, z = 0) {
    return new Float32Array([1,0,0,0, 0,1,0,0, 0,0,1,0, x,y,z,1]);
}

function fixture(knee = [.3, -.1], ankle = [.27, -.5]) {
    const nodes = [], states = [];
    for (const z of [-.08, .08]) {
        function bone(name, x, y, local = matrix()) {
            nodes.push({name: name + (z < 0 ? ".R" : ".L")});
            const world = matrix(x, y, z);
            states.push({world, final: world.slice(), inverse: matrix(), local});
        }
        bone("UpperLeg", 0, 0);
        bone("Shin", ...knee);
        bone("AnkleFoot", ...ankle);
        bone("Toe", ankle[0] + .12, ankle[1], matrix(.12));
        bone("Bend.Shin", ...knee);
    }
    const support = barefootSupport(states, {nodes}, ops.compose, ops.multiply);
    return {states, ...support};
}

function close(x, y) {
    assert.ok(Math.abs(x - y) < 1e-6, x + " != " + y);
}

const {landing} = fixture();
assert.equal(landing(218), 1);
assert.equal(landing(222.5), .5);
assert.equal(landing(227), 0);

// Обе стороны, дробное время, начало и конец плавной разгрузки стоп.
for (const index of [218.5, 222.5, 227, 233, 241, 252.5, 263.5]) {
    const {states, adjust} = fixture();
    const before = structuredClone(states);
    adjust(index);
    const offset = .031 * (index <= 241 ? 1 - landing(index) : landing(218 + (index - 241)*9/23));
    for (const i of [0, 5]) {
        const [hip, knee, ankle, toe, bend] = states.slice(i).map(b => b.world);
        close(ankle[13], -.5 - offset);
        close(ankle[12], .27);
        close(toe[13], ankle[13]);
        close(toe[12], .39);
        assert.deepEqual(ankle.slice(0, 12), matrix().slice(0, 12));
        assert.deepEqual(knee.slice(12), bend.slice(12));
        for (const [a, b, dx, dy] of [[hip, knee, .3, -.1], [knee, ankle, -.03, -.4]]) {
            close(Math.hypot(b[12]-a[12], b[13]-a[13], b[14]-a[14]), Math.hypot(dx, dy));
            // Поворот сустава должен приводить конец сегмента в новую точку.
            for (let j = 0; j < 3; ++j) close(a[12+j] + dx*a[j] + dy*a[j+4], b[12+j]);
        }
    }
    states.forEach(({world, local, final}, i) => {
        assert.deepEqual(final, world);
        assert.deepEqual(local, before[i].local);
    });
}

// Совпадение цели с тазом, недостижимая цель, вырожденная плоскость сгиба.
for (const [knee, ankle] of [[[.2, .1], [0, .031]], [[0, -.35], [0, -.8]], [[0, -.35], [0, -.1]]]) {
    const {states, adjust} = fixture(knee, ankle);
    const before = structuredClone(states);
    adjust(233);
    assert.deepEqual(states, before);
}
{
    const {states, adjust} = fixture();
    const before = structuredClone(states);
    for (const index of [0, 218, 264, 360, NaN]) adjust(index);
    assert.deepEqual(states, before);
}
