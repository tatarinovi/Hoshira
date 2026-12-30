const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const api = require("./space.js")
const browser = {}
vm.runInNewContext(fs.readFileSync(__dirname + "/space.js", "utf8"), browser)
assert.equal(typeof browser.NaomiSpace.create, "function")

function checkFrame(s, frame) {
    if (!frame.visible) {
        assert.equal(frame.support, "none")
        return
    }
    const {x, y, screen} = frame
    assert.equal(s.output, screen.name)
    assert(x - 50 >= screen.x && x + 50 <= screen.x + screen.width)
    assert(y - 180 >= screen.y && y <= screen.y + screen.height)
    for (const b of [s.window, s.island, s.dock, ...s.panels]) {
        if (b) assert(x + 50 <= b.x || x - 50 >= b.x + b.width
            || y <= b.y || y - 180 >= b.y + b.height)
    }
}

for (const backend of ["biri", "umbriel"]) {
    const s = api.demo(backend)
    const space = api.create()
    let frame = space.update(s, 0)
    assert.equal(frame.support, "window")
    assert.equal(frame.y, s.window.y)
    assert.equal(frame.x, s.window.x + s.window.width - 50)
    checkFrame(s, frame)
    const start = frame.x
    s.window.x -= 60
    frame = space.update(s, 1 / 60)
    assert(frame.moving && frame.x < start && frame.x > start - 60)
    s.window = null
    for (let i = 0; i < 70; ++i) {
        frame = space.update(s, 1 / 60)
        assert.equal(frame.support, "dock")
        checkFrame(s, frame)
    }
    assert(!frame.moving)
    assert.equal(frame.y, s.dock.y)
    s.dock = null
    assert.equal(space.update(s, 0.1).support, "floor")
    for (const flag of ["fullscreen", "overview", "blocked"]) {
        assert(!space.update({...s, [flag]: true}, 0).visible)
        assert(!space.update(s, 0).moving)
    }
    assert(!space.update({...s, screens: []}, 0).visible)
    assert(!space.update(null, 0).visible)
    console.log(backend, "window → dock → floor → hidden")
}

assert.equal(typeof browser.NaomiSpace.dockRoute, "function")
assert(!api.dockRoute(null).visible)
for (const backend of ["biri", "umbriel"]) {
    const shot = api.demo(backend)
    assert(!api.dockRoute(shot).visible) // окно заняло путь
    shot.window = null
    const {dock, panels} = shot
    const before = JSON.stringify(shot)
    const route = api.dockRoute(shot)
    const {screen, originX, floorY, px} = route
    assert(route.visible)
    assert.equal(screen.name, shot.output)
    assert.equal(px, 150)
    assert.equal(floorY, dock.y)
    assert.equal(originX + 2.21 * px, dock.x + dock.width / 2)
    assert(originX + 1.20 * px >= dock.x)
    assert(originX + 3.22 * px <= dock.x + dock.width)
    const left = originX - .34 * px, top = floorY - 1.82 * px
    assert(left >= screen.x && top >= screen.y)
    assert.equal(JSON.stringify(shot), before)

    // Свободной конечной позы недостаточно при занятой начальной точке.
    const box = {x: left, y: top, width: 2, height: 2}
    for (const obstacle of [{window: box}, {island: box}, {panels: [...panels, box]},
        {window: {...box, x: originX + 3.22 * px - 1, y: floorY - 1}},
        {dock: null}, {dock: {...dock, x: NaN}}, {dock: {...dock, width: 302}},
        {dock: {...dock, x: screen.x}}, {dock: {...dock, y: screen.y + 200}},
        {dock: {...dock, y: screen.y + screen.height}}, {screens: []}, {output: "missing"},
        {blocked: true}, {fullscreen: true}, {overview: true}])
        assert(!api.dockRoute({...shot, ...obstacle}).visible)
    for (const window of [{...box, y: top - 2}, {...box, x: left - 2}, {...box, y: floorY}])
        assert(api.dockRoute({...shot, window}).visible)
    const moved = api.dockRoute({...shot, dock: {...dock, x: dock.x + 45, y: dock.y - 16}})
    assert(moved.visible && moved.originX === originX + 45 && moved.floorY === floorY - 16)
}

function afterQuarterSecond(fps) {
    const s = api.demo("biri")
    const space = api.create()
    let result = space.update(s, 0)
    s.window.x += 120
    for (let i = 0; i < fps / 4; i++) result = space.update(s, 1 / fps)
    return result.x
}
assert(Math.abs(afterQuarterSecond(60) - afterQuarterSecond(120)) < 1e-8)

const s = api.demo("umbriel")
const space = api.create()
s.island = {x: 720, y: -56, width: 420, height: 400}
assert.equal(space.update(s, 0).x, 670)
s.window = {x: -300, y: 400, width: 320, height: 100}
assert.equal(space.update(s, 0).support, "dock")
s.window = {...s.screens[1]}
assert(!space.update(s, 0).visible)
assert(!api.create({height: 1000}).update(api.demo("biri"), 0).visible)

let seed = 42
function random(limit) {
    seed = (Math.imul(1664525, seed) + 1013904223) >>> 0
    return Math.floor(seed * limit / 4294967296)
}
for (let i = 0; i < 5000; ++i) {
    const shot = api.demo(random(2) ? "biri" : "umbriel")
    const screen = shot.screens.find(display => display.name === shot.output)
    shot.window = {x: screen.x + random(2000) - 440, y: screen.y + random(1000) - 80,
        width: 20 + random(1400), height: 20 + random(900)}
    shot.island.height = 40 + random(460)
    checkFrame(shot, space.update(shot, 1 / 60))
}
console.log("NAOMI_SPACE_JS_PASS")
