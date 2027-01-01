.pragma library
.import "MaterialTable.js" as Table

// CAM16 hue adapted from Google Material Color Utilities HctSolver.
// Copyright 2021 Google LLC. Apache-2.0, see LICENSES/MCU-Apache-2.0.txt.
// Fold the conversion from linear RGB [0,1] to [0,100] into the matrix.
function response(value) {
    const p = Math.pow(value, 0.42)
    return 400 * p / (p + 27.13)
}
function hue(r, g, b) {
    const R = response(.1200833568784504*r + .2389694492170889*g + .02795742885861124*b)
    const G = response(.05891086651375999*r + .29785502573438758*g + .03270666104008398*b)
    const B = response(.010146692491640572*r + .05364214359186694*g + .32979401770712076*b)
    return (Math.atan2((R + G - 2*B)/9, (11*R - 12*G + B)/11) * 180 / Math.PI + 360) % 360
}
function roles(r, g, b, light) {
    const index = Math.round(hue(r, g, b)) % 360
    const row = Table.rows[2 * index + (light ? 0 : 1)]
    const colors = {}
    for (let i = 0; i < Table.names.length; i++)
        colors[Table.names[i]] = '#' + row.slice(i*6, i*6 + 6)
    return colors
}
