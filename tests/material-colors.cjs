const assert = require('node:assert/strict')
const {Table, roles} = require('./qml-js.cjs')('ui/design/MaterialColors.js')
function linear(byte) {
    const v = byte / 255
    return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4
}
function luminance(hex) {
    const [r,g,b] = hex.match(/../g).map(c => linear(parseInt(c,16)))
    return .2126*r + .7152*g + .0722*b
}
const pairs = ['primary','secondary','tertiary','error'].flatMap(role => {
    const ink = 'on'+role[0].toUpperCase()+role.slice(1)
    return [[role, ink],[role+'Container',ink+'Container']]
})
pairs.push(['inverseSurface','inverseOnSurface'])
for (const bg of ['surface','surfaceContainerLow','surfaceContainer','surfaceContainerHigh','surfaceContainerHighest'])
    pairs.push([bg,'onSurface'],[bg,'onSurfaceVariant'])
assert.equal(Table.rows.length,720)
for (const row of Table.rows) {
    assert.equal(row.length,Table.names.length*6)
    const light = Object.fromEntries(Table.names.map((name,i) => [name,luminance(row.slice(i*6,i*6+6))+.05]))
    for (const [a,b] of pairs)
        assert.ok(Math.max(light[a]/light[b],light[b]/light[a]) >= 4.5, a+' / '+b)
}
const seed = [168,230,210].map(linear)
assert.notEqual(roles(...seed,true).primary, roles(...seed,false).primary)
assert.notEqual(roles(...seed,true).primary, roles(1,0,0,true).primary)
console.log('MATERIAL_CONTRAST_PASS',Table.rows.length*pairs.length)
