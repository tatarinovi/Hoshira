const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const placement = {}
vm.runInNewContext(fs.readFileSync("ui/layout/BannerPlacement.js", "utf8"), placement)
for (const edge of ["top", "bottom"]) {
    for (const side of ["left", "center", "right"]) {
        const zone = edge + "_" + side
        const layouts = {"*": {[zone]: ["notifications"]}, A: {top_right:["control"]}}
        const screens = ["A","B","C"]
        const choose = (pinned, active, primary) => placement.choose(screens,layouts,pinned,active,primary)
        assert.equal(choose("", "A", "C").zone,zone)
        assert.equal(choose("", "A", "C").output,"C")
        assert.equal(choose("B", "C", "A").output,"B")
        assert.equal(choose("removed","B","C").output,"B")
        assert.equal(placement.choose(["A"],layouts,"B","B","C").zone,"top_right")
    }
}
console.log("BANNER_PLACEMENT_PASS")
