"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const NaomiHeadset = require("./behavior/headset.js");
const NaomiBehavior = require("./behavior/behavior.js");
const desktop = {NaomiHeadset};
vm.runInNewContext(fs.readFileSync(__dirname + "/desktop.js", "utf8"), desktop);

const on = "Headset.On", off = "Headset.Off", idle = "Standing.Idle";
const durationsMs = {[on]: 5200, [off]: 5200};
function scene() {
    const headset = desktop.desktopHeadset(durationsMs);
    const behavior = NaomiBehavior.create({headset, durationsMs});
    const step = (ms, headphones, signals) =>
        behavior.update({animate: true, music: false, headphones, ...signals}, ms);
    return {step, headset};
}

// Первый кадр WebGL предшествует получению настроек QML.
{
    const {step, headset} = scene();
    assert.equal(step(0, undefined).clip, idle);
    assert.equal(step(50, true).clip, idle);
    assert.equal(headset.visible, true);
    assert.equal(step(550, true).clip, idle);
    assert.equal(step(600, false).clip, off);
    assert.equal(headset.visible, true);
    assert.equal(step(1700, false).elapsedMs, 1100);
    assert.equal(step(5800, false).clip, idle);
    assert.equal(headset.visible, false);
    assert.equal(step(5900, true).clip, on);
    assert.equal(headset.visible, false);
    for (let i = 1; i < 52; ++i) {
        const frame = step(5900 + 100*i, true);
        assert.equal(frame.clip, on);
        assert.equal(frame.elapsedMs, 100*i);
        assert.equal(headset.visible, i > 9);
    }
    assert.equal(step(11100, true).clip, idle);
    assert.equal(headset.visible, true);
}

// Разворот жеста не меняет фазу кистей и оголовья.
{
    const {step} = scene();
    step(0, false);
    assert.equal(step(100, true).clip, on);
    const reverse = step(2100, false);
    assert.equal(reverse.clip, off);
    assert.ok(Math.abs(NaomiHeadset.position(off, reverse.elapsedMs, durationsMs) - 2000) < .01);
    assert.ok(Math.abs(step(2100, true).elapsedMs - 2000) < .01);
}

// Без анимации не оставляем жест на паузе даже при смене режима в середине.
{
    const {step, headset} = scene();
    step(0, false);
    step(20, true);
    assert.equal(step(220, true, {animate: false}).clip, idle);
    assert.equal(headset.visible, true);
    assert.equal(step(220, true).clip, idle);
    assert.equal(step(320, false, {animate: false}).clip, idle);
    assert.equal(headset.visible, false);
    assert.equal(step(420, false).clip, idle);
}

// Уже надетые наушники не надеваются повторно. Ручной выбор имеет приоритет.
{
    const {step, headset} = scene();
    const song = {music: true};
    assert.equal(step(0, false, song).clip, on);
    assert.equal(step(5300, true, song).clip, "Music.Nod");
    assert.equal(step(5400, false, song).clip, off);
    assert.equal(step(10800, false, song).clip, "Music.Nod");
    assert.equal(headset.visible, false);
    assert.equal(step(10900, false).clip, idle);
    assert.equal(step(11000, false, song).clip, on);
}
