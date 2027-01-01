// Проверяем порядок и отсутствие пересечений в той же функции, что вызывает EdgePanel.
const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const layout = {}
vm.runInNewContext(fs.readFileSync("ui/layout/PanelLayout.js", "utf8"), layout)

const natural = {workspaces:280, tasks:1500, keyboard:42, ai_usage:68, wifi:22, wired:22, offline:22, bluetooth:22, monitor:22, mic:22, sound:22, battery:56, bell:22, game:22, control:32, tray:288, notifications:89, island:448}
const legacy = {top_right:["tray","indicators","notifications"]}
const prefs = {hidden_indicators:["keyboard","network","mic"], indicator_order:["sound","battery"]}
const expanded = layout.expand(legacy,prefs)
assert.deepEqual([...expanded.top_right],["tray","sound","battery","bluetooth","monitor","bell","control","notifications"])
assert.equal(layout.expand(expanded,prefs),expanded)
assert.deepEqual([...layout.expand({top_left:["keyboard","status_icons"]},prefs).top_left],["sound","battery","bluetooth","monitor","bell"])
assert.equal(layout.withGame(expanded, false), expanded)
assert.deepEqual([...layout.withGame(expanded, true).top_right].slice(-3), ["game", "control", "notifications"])
assert.ok(!expanded.top_right.includes("game"))
const moved = layout.withGame({top_right:["tray"],bottom_left:["control"]}, true)
assert.deepEqual([...moved.bottom_left], ["game", "control"])
assert.deepEqual([...moved.top_right], ["tray"])
assert.deepEqual([...layout.withGame({bottom_center:["tasks"]}, true).bottom_right], ["game"])
assert.equal(Object.keys(layout.withGame({}, true)).length, 0)
// The outer margin changes independently of the inset and item gap.
for (const outer of [8, 0]) {
    const rows = [["workspaces"], ["island"], ["control","notifications"]]
    const plan = layout.plan(rows, 1920, natural, 8, 8, 32, 0, outer)
    const {items, pills} = layout.place(plan, 410)
    assert.equal(pills[0].x, outer)
    assert.equal(pills[1].x + pills[1].width, 1920 - outer)
    assert.equal(items.workspaces.x, outer + 8)
    assert.equal(items.island.x, 755)
    assert.equal(items.notifications.x - items.control.x, natural.control + 8)
}
const keys = Object.keys(natural)
let seed = 51
function pick(n) {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
    return Math.floor(seed / 4294967296 * n)
}

for (const outer of [8, 0]) for (let i = 0; i < 15000; ++i) {
    const slots = [[], [], []]
    const pending = keys.slice()
    while (pending.length) {
        const [name] = pending.splice(pick(pending.length), 1)
        if (pick(5)) slots[pick(3)].push(name)
    }
    const width = 320 + pick(3120)
    const media = pick(2) ? 116 : 0
    const plan = layout.plan(slots, width, natural, 8, pick(2) ? 8 : 0, 32, media, outer)
    const {items, pills} = layout.place(plan, Math.min(plan.widths.island, 352 + pick(97)))
    assert.ok(pills.length <= 4)
    assert.deepEqual(Object.keys(items).filter(key => key !== "transport"), slots.flat())
    if (items.transport) assert.ok(media && items.island)
    let end = outer
    for (const item of Object.values(items)) {
        assert.ok(item.x >= end && item.width > 0 && item.x + item.width <= width - outer)
        end = item.x + item.width
    }
}

const line = layout.lineDefault()
const dynamic = {top_center:["island"],bottom_left:["tasks"],bottom_right:["notifications"]}
const combined = layout.withDock(line, dynamic)
assert.deepEqual([...combined.bottom_left], ["tasks"])
assert.equal(combined.bottom_right, undefined)
assert.equal(line.bottom_left, undefined)
assert.deepEqual(dynamic.top_center, ["island"])
assert.equal(layout.withDock(line, {}).bottom_center, undefined)
for (const width of [1024,1280,1440,1920,2560]) for (const busy of [false,true]) {
    const visible = [line.top_left, busy ? line.top_midleft : ["weather"], line.top_center, line.top_midright, line.top_right.filter(n => !["offline","wired","bell"].includes(n))]
    const sizes = {...natural, start:44, weather:76, activities:182, clock:200, player:216, workspaces:160, tray:96, ai_usage:48}
    const plan = layout.plan(visible,width,sizes,8,0,32,116,8)
    const items = layout.place(plan,0).items
    assert.equal(items.transport, undefined)
    assert.equal(items.start.x, 8)
    if (width >= 1440) assert.equal(items.clock.x + items.clock.width / 2, width / 2)
    if (width >= 1920) assert.equal(items.player.width, sizes.player)
    assert.equal(!!items.activities, busy)
    let end = 0
    for(const name of visible.flat()) {
        const item = items[name]
        assert.ok(item.x >= end && item.width > 0 && item.x + item.width <= width)
        end = item.x + item.width
    }
}
// Exercise hidden zones, uneven trays and user-defined orders in Line.
for (let i = 0; i < 4000; ++i) {
    const slots = [[], [], [], [], []]
    for (const name of Object.values(line).flat())
        if (pick(4)) slots[pick(5)].push(name)
    const width = 800 + pick(2400)
    const sizes = {...natural, start:44, weather:76, activities:182, clock:197, player:216}
    const {items} = layout.place(layout.plan(slots,width,sizes,8,0,32,0,8),0)
    assert.deepEqual(Object.keys(items), slots.flat())
    let end = 8
    for (const item of Object.values(items)) {
        assert.ok(item.x >= end && item.width > 0 && item.x + item.width <= width - 8)
        end = item.x + item.width
    }
}
console.log("PANEL_LAYOUT_PASS")
