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

// Прозрачный слой уменьшается в два раза за проход. Между кадрами
// одного размера не создаём новые буферы.
{
    const reductions = [];
    let buffers = 0;
    const gl = {
        getParameter: () => 4096,
        createFramebuffer() { buffers++; return {}; },
        deleteFramebuffer() { buffers--; },
        bindFramebuffer() {}, createRenderbuffer() {}, deleteRenderbuffer() {},
        bindRenderbuffer() {}, renderbufferStorage() {}, framebufferRenderbuffer() {}, viewport() {},
        blitFramebuffer(x,y,w,h,dx,dy,dw,dh) { reductions.push([w,h,dw,dh]); }
    };
    const aa = desktop.desktopAA(gl);
    aa.begin(192,294);
    aa.finish();
    assert.deepEqual(reductions, [[768,1176,384,588],[384,588,192,294]]);
    aa.begin(192,294);
    assert.equal(buffers,2);
    aa.begin(440,600);
    assert.equal(buffers,1);
    aa.begin(2000,2400);
    assert.equal(buffers,0);
}

// Наклон сохраняет проекцию захвата, ограничен и отключается вместе с движением.
{
    let m, pan;
    const gl = {
        uniformMatrix4fv(key, transpose, matrix) { m = matrix; },
        uniform2f(key, x, y) { pan = [x,y]; }
    };
    for (const swing of [-4,-.5,0,.5,4]) {
        desktop.desktopPose(gl, {}, {swing, animate:true}, 1.7, .95);
        assert.ok(Math.abs(m[1]) <= .11);
        assert.ok(Math.abs(m[4]*.82*1.7 + pan[0]) < 1e-8);
        assert.ok(Math.abs(m[5]*.82*.95 + pan[1] - .82*.95) < 1e-8);
    }
    desktop.desktopPose(gl, {}, {swing:1, animate:false, turn:90}, 1, 1);
    assert.equal(m[2],1);
    assert.deepEqual(pan,[0,0]);
}
