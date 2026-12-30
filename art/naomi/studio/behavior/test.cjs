"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const {create, fromShell} = require("./behavior.js");
const Headset = require("./headset.js");

const browser = {};
vm.runInNewContext(fs.readFileSync(__dirname + "/behavior.js", "utf8"), browser);
assert.equal(browser.NaomiBehavior.create().update({}, 0).state, "idle");

const night = {hour: 23, inactiveMs: 60000};
const automatic = [
    [night, "Yawn"],
    [{hour: 12, inactiveMs: 60000}, "Weight.Shift"],
    [{hour: 12, inactiveMs: 180000}, "Yawn"],
    [{hour: 7, inactiveMs: 30000}, "Stretch"],
    [{inactiveMs: 22000, emptyDesktop: true}, "Turn.90"],
    [{inactiveMs: 40000, emptyDesktop: true}, "Bored"],
    [{inactiveMs: 55000, atEdge: true}, "Edge.Lean"]
];
for (const [input, clip] of automatic) {
    const {update} = create();
    assert.equal(update(input, 0).clip, clip);
    assert.equal(update({...input, inactiveMs: 0}, 1000).clip, "Standing.Idle");
    assert.notEqual(update(input, 10000).clip, clip); // Прерывание сохраняет паузу.
}

{
    const {update} = create({durationsMs: {Yawn: 2000}});
    assert.equal(update(night, 0).state, "sleepy");
    assert.equal(update(night, 1999).state, "sleepy");
    assert.equal(update(night, 2000).state, "idle");
    assert.equal(update(night, 97000).state, "sleepy");
    assert.equal(update({...night, reaction: "Listening"}, 97320).state, "listening");
    assert.equal(update({...night, reaction: "Thinking", petting: true}, 97400).state, "thinking");
    assert.equal(update({...night, reaction: "Responding", music: true}, 97450).state, "speaking");
    assert.equal(update({reaction: "Happy"}, 97460).state, "pleased");
    assert.equal(update({reaction: "Surprised"}, 97470).state, "curious");
    assert.equal(update({reaction: "Error", music: true}, 97480).state, "idle");
    assert.equal(update({reaction: "Sad"}, 97490).state, "idle");
    assert.equal(update({reaction: "Idle", music: true}, 97500).state, "music");
}

{
    const {update} = create();
    const near = {cursorNear: true, music: true};
    assert.equal(update(near, 0).state, "music");
    assert.equal(update(near, 179).gazeTarget, false);
    assert.equal(update(near, 180).gazeTarget, true);
    assert.equal(update(near, 5180).state, "music");
    assert.equal(update(near, 5900).state, "music");
    update({}, 6000);
    assert.equal(update(near, 6200).state, "music");
    assert.equal(update(near, 8679).state, "music");
    assert.equal(update(near, 8680).state, "curious");
    assert.equal(update({...near, petting: true}, 8800).clip, "Petting");
    assert.equal(update(near, 9000).gazeTarget, false);
    assert.equal(update(near, 30000).gazeTarget, false);
    update({}, 30001);
    update(near, 30002);
    assert.equal(update(near, 30200).state, "curious");
    assert.equal(update({}, 30201).state, "idle");
}

{
    const {update} = create();
    const preview = {forceState: "sleepy", music: true};
    assert.equal(update({...preview, busy: true}, 0).reason, "busy");
    assert.equal(update(preview, 100).state, "sleepy");
    assert.equal(update(preview, 260).elapsedMs, 160);
    const during = update({music: true}, 260);
    assert.equal(during.state, "music");
    assert.equal(during.weights.Yawn, 0.5);
    assert.equal(during.weights["Standing.Idle"], 0.5);
    const releasing = update({forceState: ""}, 420);
    assert.equal(releasing.state, "idle");
    assert.equal(releasing.weights.Yawn, 0.25);
    assert.equal(releasing.weights["Music.Nod"], 0.5);
    assert.deepEqual(update({}, 420 + releasing.blendMs).weights, {"Standing.Idle": 1});
    assert.throws(() => update({}, NaN), RangeError);
    assert.throws(() => update({}, 0), RangeError);
}

{
    const space = {id: "18446744073709551615", active: true, output: "DP-1", active_window: null};
    const desktop = {workspaces: [space], windows: [{workspace: "18446744073709551614"}]};
    const shell = {
        output: "DP-1", link: {desktop, naomiChat: {reaction: "Listening"}},
        actor: {cursorHere: true, stroke: {energy: 0}, lean: {edge: -1}},
        pointer: {present: true}, music: {listening: true}, hour: 23,
        idle: {tracking: true, inactivity: {isIdle: true}}
    };
    assert.deepEqual(fromShell(shell), {...night, reaction: "Listening", emptyDesktop: true,
        atEdge: true, petting: false, cursorNear: true, music: true, busy: false});
    assert.equal(fromShell({...shell, output: "DP-2"}).emptyDesktop, false);
    assert.equal(fromShell({}).emptyDesktop, false);
    desktop.windows.push({workspace: space.id});
    assert.equal(fromShell(shell).emptyDesktop, false);
    shell.idle.tracking = false;
    assert.equal(fromShell(shell).inactiveMs, 0);
}

const on = "Headset.On", off = "Headset.Off", nod = "Music.Nod";
const durationsMs = {[on]: 5200, [off]: 5200, [nod]: 4000};
function scene() {
    const headset = Headset.create(durationsMs);
    const {update} = create({durationsMs, headset});
    return {headset, step: (ms, music, input) => update({music, ...input}, ms)};
}

{
    const {headset, step} = scene();
    assert.equal(step(0, true).clip, on);
    step(900, true);
    assert.equal(headset.visible, false);
    step(901, true);
    assert.equal(headset.visible, true);
    assert.equal(step(5199, true).clip, on);
    const start = step(5200, true);
    assert.equal(start.clip, nod);
    assert.equal(start.elapsedMs, 0);
    assert.deepEqual(step(5360, true).weights, {[on]: .5, [nod]: .5});
    assert.equal(step(13700, true).elapsedMs, 8500);
    assert.equal(step(13800, true, {petting: true}).clip, "Petting");
    assert.equal(headset.visible, true);
    assert.equal(step(18800, true).clip, nod);
    assert.equal(step(19000, false).clip, off);
    assert.equal(step(19160, false).weights[off], .5);
    assert.equal(step(24199, false).clip, off);
    assert.equal(headset.visible, false);
    assert.equal(step(24200, false).clip, "Standing.Idle");
    assert.deepEqual(step(24850, false).weights, {"Standing.Idle": 1});
}

// Стоп и новый старт на каждом кадре захвата, переноса и посадки.
for (let frame = 1; frame < 156; frame++) {
    const {step} = scene();
    const ms = frame * 1000 / 30;
    step(0, true);
    const reverse = step(ms, false);
    assert.equal(reverse.clip, off);
    assert.ok(Math.abs(Headset.position(off, reverse.elapsedMs, durationsMs) - ms) < .01);
    const resume = step(ms, true);
    assert.equal(resume.clip, on);
    assert.ok(Math.abs(resume.elapsedMs - ms) < .01);
    assert.equal(step(5201, true).clip, nod);
}

{
    const {step, headset} = scene();
    step(0, true);
    assert.equal(step(0, false).clip, "Standing.Idle");
    step(10, true);
    assert.equal(step(50, false).clip, off);
    assert.equal(step(100, false).clip, "Standing.Idle");
    assert.equal(headset.visible, false);
    step(120, true);
    assert.equal(step(1800, true, {busy: true}).reason, "busy");
    assert.equal(headset.visible, false);
    assert.equal(step(2000, true).clip, on);
    assert.equal(step(5900, true, {reaction: "Responding"}).state, "speaking");
    assert.equal(headset.visible, true);
    assert.equal(step(6400, false, {petting: true}).clip, "Petting");
    assert.equal(step(6700, false).clip, off);
    assert.equal(step(6900, true, {forceState: "sleepy"}).clip, "Yawn");
    assert.equal(step(7000, true).clip, nod);
    step(7100, true, {cursorNear: true});
    assert.equal(step(7300, true, {cursorNear: true}).clip, "Cursor.Look");
    assert.equal(step(7400, true).clip, nod);
}

{
    const {step, headset} = scene();
    assert.equal(step(0, true, {headphones: true}).clip, nod);
    assert.equal(step(6000, false, {headphones: true}).clip, "Standing.Idle");
    assert.equal(headset.visible, false); // Ручным аксессуаром автомат не владеет.
    step(6100, true);
    step(12000, true);
    headset.reset(true); // Сняли вручную во время песни.
    assert.equal(step(12100, true).clip, nod);
    assert.equal(headset.visible, false);
    assert.equal(step(12200, false).clip, "Standing.Idle");
    assert.equal(step(12300, true).clip, on);
    assert.equal(Headset.create({[on]: 5200}), null);
}

// Два часа при 60 Гц. Частые прерывания, длительное наведение, тишина, диалог и музыка.
{
    const {update} = create();
    const seen = new Set();
    for (let frame = 0; frame < 432000; frame++) {
        const now = frame * 1000 / 60;
        const phase = now % 180000;
        const input = {
            hour: 23, inactiveMs: phase, emptyDesktop: true, atEdge: true,
            cursorNear: phase < 4000 || (phase >= 6000 && phase < 20000), petting: phase < 4000 && frame % 5 === 0,
            music: phase < 30000, reaction: phase < 35000 && phase >= 30000 ? "Responding" : "Idle"
        };
        const sample = update(input, now);
        seen.add(sample.clip);
        const weights = Object.values(sample.weights);
        assert.ok(weights.every(value => value >= 0 && value <= 1));
        assert.ok(Math.abs(weights.reduce((a, b) => a + b) - 1) < 1e-10);
        if (input.reaction === "Responding") assert.equal(sample.state, "speaking");
    }
    assert.equal(seen.size, 10);
}
console.log("NaomiBehavior OK");
