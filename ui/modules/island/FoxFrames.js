.pragma library
.import "FoxSprite.js" as Sprite

// All monitors share only immutable resting frames. Colours stay per canvas.
var breaths = []
function frame(pose) {
    if (pose.rest !== 1 || Math.abs(pose.x) + Math.abs(pose.y) + Math.abs(pose.tail) + Math.abs(pose.head) > 0.001)
        return runs(Sprite.render(pose))
    const index = Math.round(pose.breath * 20)
    if (!breaths[index]) {
        const next = runs(Sprite.render({rest: 1, breath: index / 20}))
        breaths[index] = breaths.find(row => row && row.length === next.length && row.every((v,i) => v === next[i])) || next
    }
    return breaths[index]
}

function runs(cells) {
    const result = []
    for (let y = 0; y < Sprite.H; y++) {
        let x = 0
        while (x < Sprite.W) {
            const id = cells[y * Sprite.W + x]
            let end = x + 1
            while (end < Sprite.W && cells[y * Sprite.W + end] === id) end++
            if (id) result.push(id, x, y, end - x)
            x = end
        }
    }
    return result
}
