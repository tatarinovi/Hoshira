"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const {create, weight} = require("./dialogue.js");
const review = require("../../master/review/controls.json");

// В обычном script нет Node, DOM, таймеров, транспорта и сохранённого состояния.
const browser = {};
vm.runInNewContext(fs.readFileSync(require.resolve("./dialogue.js"), "utf8"), browser);
assert.equal(browser.NaomiDialogue.create().update({}, 0).state, "idle");

const jaw = c => weight("Skin.CrownToFeet", "JawOpen", c);
const mouth = (key, c) => weight("Accent.Mouth", key, c);
const pupil = (key, c) => weight("Eye.Pupil.L", key, c);
const near = (x, y) => assert.ok(Math.abs(x - y) < 1e-9, x + " ≠ " + y);

assert.equal(weight("Skin.CrownToFeet", "ShoulderLift.L", {}), null);
assert.equal(weight("Hair.Back", "Headset.Press", {}), null);
assert.equal(weight("Coat", "JawOpen", {}), null);
assert.equal(weight("Eye.Brow.L", "BrowUp.R", {}), null);
assert.equal(pupil("Blink.L", {}), 0);
const mixed = {"Viseme.A":1, "Face.Surprised":.5, "Face.SoftSmile":.5, "Jaw.Open":.5};
near(jaw(mixed), (.833 + .717 * .5 + .5) / 2.5);
near(mouth("JawOpen", mixed), .2);
near(mouth("SoftSmile", mixed), .2);
near(mouth("Viseme.O", mixed), .2);
near(mouth("Viseme.A", mixed), .4);
near(mouth("LipRoll", mixed), 1);
near(mouth("LipRoll", {"Viseme.M":1}), 0);
const eyes = {"Face.Content":.3, "Face.Wink.L":.1, "Lid.Close.L":.1,
    "Gaze.X":1, "Gaze.Z":-1, "Face.Surprised":.8, "Face.SoftSmile":1};
near(pupil("PupilArc", eyes), 1);
near(pupil("LookLeft", eyes), .25);
near(pupil("LookDown", eyes), .25);
near(pupil("EyeWide.L", eyes), .4);
near(pupil("CheekLift.L", eyes), .1);
near(weight("Eye.Pupil.R", "Content.R", eyes), .3);
near(weight("Eye.Brow.L", "BrowUp.L", eyes), .86 * .8 + .19 * .3 + .08);

const face = create();
const states = ["idle","curious","sleepy","listening","thinking","speaking","pleased","music"];
const snapshots = states.map(state => {
    const result = face.update({state, gazeX:2, gazeZ:-2}, 0);
    assert.equal(result.state, state);
    assert.equal(result.speaking, false);
    assert.deepEqual(Object.keys(result.controls).sort(), review.controls.slice().sort());
    for (const [key, value] of Object.entries(result.controls))
        assert.ok(value <= 1 && value >= (/^(Gaze|Brow)\./.test(key) ? -1 : 0));
    return JSON.stringify(result.controls);
});
assert.equal(new Set(snapshots).size, states.length);
const closed = face.update({gazeX:1}, 2500).controls;
near(pupil("Blink.L", closed), 1);
near(pupil("LookLeft", closed), 0);
near(pupil("Blink.L", face.update({}, 2700).controls), 0);

for (const text of ["АИЭУОМФ", "aieUomf"]) {
    face.say(text, 0);
    const seen = new Set();
    for (let now = 0; now < 1000; now += 8) {
        const {controls} = face.update({}, now);
        for (const key of "AIEUOMF") if (controls["Viseme." + key] > .5) seen.add(key);
    }
    assert.equal([...seen].join(""), "AIEUOMF");
}
face.say("А, о... Я", 0);
assert.ok(jaw(face.update({}, 53).controls) > .5);
near(jaw(face.update({}, 200).controls), 0);
assert.ok(jaw(face.update({}, 350).controls) > .5);
near(jaw(face.update({}, 680).controls), 0);
assert.ok(jaw(face.update({}, 820).controls) > .5);
assert.equal(face.update({}, 900).speaking, false);
face.say("   ", 950);
assert.equal(face.update({}, 960).speaking, false);
face.say("А".repeat(1000000), 1000);
face.cancel();
assert.equal(face.update({}, 1050).speaking, false);
face.say("А", 1100);
face.append("О", 1120);
near(face.update({}, 1150).controls["Viseme.A"], .73);
near(face.update({}, 1260).controls["Viseme.O"], .77);
face.say("М", 1270);
near(jaw(face.update({}, 1300).controls), 0);
face.cancel();

const chat = {masked:false, quickBlocked:false, canReact:true, reaction:"Listening",
    persona:{enabled:true, integration:"system", reactions:true}};
const sample = (now, context = chat) => face.update({chat:context}, now);
const event = (item, now, context = chat) => face.receive(item, context, now);
const start = (id, now) => event({event:"started", user:{role:"user", text:"Вопрос"},
    message:{id, role:"assistant", status:"pending"}}, now);
const delta = text => ({event:"delta", text});
const finish = (id, status, text) => ({event:"finished", message:{id, role:"assistant", status, text}});
event({event:"opened", rows:[finish(1, "ok", "История").message]}, 0);
event(delta("Без начала"), 0);
assert.equal(sample(1).speaking, false);
assert.equal(sample(2).state, "listening");
start(2, 10);
assert.equal(sample(11, {...chat, reaction:"Thinking"}).state, "thinking");
event(delta("А"), 20);
event(delta("о"), 30);
assert.equal(sample(60, {...chat, reaction:"Responding"}).state, "speaking");
event(finish(2, "ok", "Ао"), 80);
near(sample(180).controls["Viseme.O"], .77);
assert.equal(sample(250).speaking, false); // Без повторного чтения полного ответа.
for (const [reaction, state] of [["Happy","pleased"], ["Surprised","curious"],
    ["Sad","listening"], ["Error","listening"]])
    assert.equal(sample(260, {...chat, reaction}).state, state);
start(3, 270);
event(finish(3, "ok", "А"), 280);
assert.ok(jaw(sample(320).controls) > .5);

for (const item of [finish(4, "cancelled", "А"), finish(4, "error", "А"),
    {event:"cleared"}, {event:"error"}]) {
    start(4, 400);
    event(delta("А"), 410);
    assert.ok(sample(450).speaking);
    event(item, 460);
    assert.equal(sample(461).speaking, false);
    near(jaw(sample(462).controls), 0);
}

for (const protection of [{masked:true}, {quickBlocked:true}, {secured:true}, {available:false},
    {canReact:false}, {onDesktop:false}, {persona:{...chat.persona, reactions:false}},
    {persona:{...chat.persona, integration:"none"}}, {masked:undefined}]) {
    const hidden = {...chat, ...protection};
    start(5, 500);
    event(delta("А"), 510);
    const masked = sample(550, hidden);
    assert.equal(masked.state, "idle");
    assert.equal(masked.speaking, false);
    near(jaw(masked.controls), 0);
    event(delta("о"), 560);
    event(finish(5, "ok", "Ао"), 570);
    assert.equal(sample(580).speaking, false);
    start(6, 590);
    event(delta("О"), 600, hidden);
    assert.equal(sample(630).speaking, false);
}
start(7, 700);
event(delta("А"), 710);
assert.equal(face.update({}, 750).speaking, false);

// При наличии экспорта сверяем реальные имена GLB и число ненулевых
// драйверов на каждом эталонном кадре Blender.
if (process.argv[2]) {
    const file = fs.readFileSync(process.argv[2]);
    assert.equal(file.toString("ascii", 0, 4), "glTF");
    const doc = JSON.parse(file.toString("utf8", 20, 20 + file.readUInt32LE(12)));
    const channels = doc.meshes.flatMap(mesh =>
        (mesh.extras?.targetNames || []).map(key => [mesh.name, key]));
    const mapped = channels.filter(([mesh, key]) => weight(mesh, key, {}) !== null);
    assert.equal(mapped.length, 198);
    const counts = review.samples.map(c => mapped.filter(([mesh, key]) => weight(mesh, key, c) > 0).length);
    assert.deepEqual(counts, review.active_shapes);
    console.log("GLB", mapped.length, counts);
}
console.log("NaomiDialogue OK");
