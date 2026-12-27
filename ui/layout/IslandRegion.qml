pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// Match the glass arc at pixel centres. Each rectangle covers both its top
// and bottom scanlines. Keep the rectangles across resizes and animations.
Region {
    id: mask
    required property Item surface
    required property real corner
    readonly property int r: Math.max(0, Math.min(Math.round(corner), Math.floor(surface.height/2), Math.floor(surface.width/2)))
    x: Math.round(surface.x)
    y: Math.round(surface.y) + r
    width: Math.round(surface.width)
    height: Math.max(0, Math.round(surface.height) - 2*r)

    readonly property Component band: Component {
        Region {
            required property int row
            readonly property int cut: Math.round(mask.r - Math.sqrt(Math.max(0,
                mask.r*mask.r - (mask.r-row-0.5)*(mask.r-row-0.5))))
            x: mask.x + cut
            y: mask.y - mask.r + row
            width: row < mask.r ? Math.max(0, mask.width - 2*cut) : 0
            height: row < mask.r ? mask.height + 2*(mask.r-row) : 0
        }
    }
    function ensureBands(): void {
        for (let row = regions.length; row < r; ++row)
            regions.push(band.createObject(mask, {row: row}));
    }
    onRChanged: if (band) ensureBands()
    Component.onCompleted: ensureBands()
}
