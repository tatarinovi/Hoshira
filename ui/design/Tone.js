function isLight(prefs, minute, luma) {
    if (prefs.theme_mode === "schedule") {
        const start = prefs.light_start ?? 480, end = prefs.dark_start ?? 1170
        return start < end ? minute >= start && minute < end : minute >= start || minute < end
    }
    if (prefs.theme_mode === "wallpaper" && luma >= 0) return luma >= 0.55
    return prefs.theme === "light"
}

// A small grid in visible desktop coordinates, after PreserveAspectCrop.
function average(grid, left, top, width, height) {
    if (!grid?.length) return -1
    const side = Math.round(Math.sqrt(grid.length))
    let sum = 0, count = 0
    for (let y = Math.max(0,Math.floor(top*side)); y < Math.min(side,Math.ceil((top+height)*side)); y++)
        for (let x = Math.max(0,Math.floor(left*side)); x < Math.min(side,Math.ceil((left+width)*side)); x++) {
            sum += grid[y*side+x]
            count++
        }
    return count ? sum/count : -1
}
