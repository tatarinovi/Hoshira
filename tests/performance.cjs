const fs = require('fs'), vm = require('vm'), assert = require('assert')
const Sprite = require('../ui/modules/island/FoxSprite.js')
const ctx = vm.createContext({ Sprite })
for (const file of ['MessageBlocks','FoxFrames'])
    vm.runInContext(fs.readFileSync('ui/modules/island/'+file+'.js','utf8').replace(/^\..*$/gm,''),ctx)
const cache = {}
const text = 'Intro\r\n~~~js\r\n123\r\n~~~\r\n![blocked](file)\n~~~\nnext\n~~~\nlast'
for (let n=0;n<=text.length;n++) {
    const part = text.slice(0,n)
    assert.deepStrictEqual(ctx.splitBlocks(part,cache),ctx.splitBlocks(part,{}))
}
const rows = ctx.splitBlocks(text,cache)
assert.strictEqual(rows[0],cache.blocks[0])
assert.strictEqual(rows[2].text,'blocked')
assert.strictEqual(ctx.splitBlocks('new',cache)[0].text,'new')
for (let i=0;i<=26;i++) {
    const pose = {rest:1, breath:i/20, x:0, y:0, tail:0, head:0}
    const runs = ctx.frame(pose)
    assert.strictEqual(ctx.frame(pose),runs)
    const pixels = Array(Sprite.W*Sprite.H).fill(0)
    for (let n=0;n<runs.length;n+=4) {
        const start = runs[n+2]*Sprite.W+runs[n+1]
        pixels.fill(runs[n],start,start+runs[n+3])
    }
    assert.deepStrictEqual(pixels,Sprite.render(pose))
}
console.log("CACHED_FRAMES_AND_MARKDOWN_PASS")
