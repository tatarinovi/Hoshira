const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const stream = {}
vm.runInNewContext(fs.readFileSync("ui/services/audio/Streams.js", "utf8"), stream)

const mic = {audio: {}, isSink: false}
const out = {audio: {}, isSink: true}
const make = properties => ({audio: {}, isStream: true, ready: true, properties})
const first = make({"application.id": "org.example.Game.desktop", "application.name": "Render"})
const second = make({"application.id": "org.example.Game", "application.name": "Audio"})
const other = make({"application.process.binary": "/usr/bin/record", "application.icon-name": "recorder"})
const links = [
    {source: first, target: out, state: 1},
    {source: first, target: out, state: 1},
    {source: second, target: out, state: 1},
    {source: other, target: out, state: 0},
    {source: out, target: other, state: 1},
    {source: mic, target: other, state: 0}
]
assert.equal(stream.activeStreams(links, 1, true).length, 0)
links.at(-1).state = 1
assert.deepEqual([...stream.activeStreams(links, 1, true)], [other])
const lookup = id => id === "org.example.Game" ? {id, name: "Игра", icon: "game"} : null
const icon = value => value && "image://" + value
const groups = stream.groupStreams(stream.activeStreams(links, 1, false), lookup, icon)
assert.equal(groups.length, 1)
assert.equal(groups[0].name, "Игра")
assert.equal(groups[0].icon, "image://game")
assert.deepEqual([...groups[0].nodes], [first, second])
const fallback = stream.groupStreams([other], lookup, icon)[0]
assert.equal(fallback.name, "record")
assert.equal(fallback.icon, "image://recorder")
console.log("AUDIO_STREAMS_PASS")
