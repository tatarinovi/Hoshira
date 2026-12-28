const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const timing = {}
vm.runInNewContext(fs.readFileSync("ui/services/island/TimedLines.js","utf8"), timing)

const example = {trackId: "demo", lyrics: {trackId:"demo", synced:true, lines:[
    {time:3.25,text:"B"}, {time:null,text:"X"}, {time:-1,text:"X"}, {time:1,text:"A"}
]}}
const lines = timing.fromYandex(example)
assert.equal(lines.length, 2)
assert.equal(timing.indexAt(lines,0), -1)
assert.equal(lines[timing.indexAt(lines,3.25)].text, "B")
assert.equal(lines[timing.indexAt(lines,2)].text, "A")
assert.equal(timing.fromYandex({...example,trackId:"other"}).length, 0)
assert.equal(timing.fromYandex({...example,lyrics:{...example.lyrics,synced:false}}).length, 0)

const local = timing.fromMpris({"xesam:asText":"[offset:+250]\n[00:04.25][00:06.250]X\r\n[00:05]Y"})
assert.equal(local.length, 3)
assert.equal(local[0].time, 4)
assert.equal(local[1].time, 4.75)
assert.equal(local[2].time, 6)
assert.equal(timing.fromMpris({"xesam:asText":"Без меток времени"}).length,0)
console.log("TIMED_LINES_PASS")

assert.equal(timing.compactTiming(lines,0.49,10).index,-1)
assert.equal(timing.compactTiming(lines,0.5,10).index,0)
assert.equal(timing.compactTiming(lines,1.625,10).fraction,0.5)
assert.equal(timing.compactTiming(lines,2.75,10).index,1)
assert.equal(timing.compactTiming(lines,9.5,10).fraction,1)
const sample = {trackName:"Example",artistName:"Demo",duration:122,syncedLyrics:"[00:04]A\n[00:08]B"}
assert.equal(timing.matchLrc([sample],"Example","Demo feat. Other",120).length,2)
assert.equal(timing.matchLrc([sample],"Example","Other",120).length,0)
assert.equal(timing.matchLrc([sample],"Example","Demo",70).length,0)
assert.equal(timing.matchLrc([sample],"Unknown","Demo",120).length,0)

const mixed = timing.timeline([1, null, 4, 2, 2, -1, 5].map(time => ({time})))
for (const [time, row] of [[0,-1],[1,0],[2,4],[4,4],[5,6],[1,0]])
    assert.equal(mixed[timing.indexAt(mixed,time)]?.row ?? -1,row)
