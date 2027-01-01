const icons = ["wifi", "wired", "offline", "bluetooth", "monitor", "mic", "sound", "battery", "bell"]

function lineDefault() {
    return {top_left:["start","workspaces"], top_midleft:["weather","activities"], top_center:["clock"],
        top_midright:["player"],
        top_right:["tray","keyboard","ai_usage","mic","monitor","wifi","wired","offline","bluetooth","sound","battery","control","notifications","bell"]}
}

// Line owns only the upper strip. Retain the dock on its configured monitor
// and side, including a deliberately hidden dock. Never mutate either map.
function withDock(line, dynamic) {
    const result = Object.assign({}, line)
    for (const edge of ["bottom_left", "bottom_center", "bottom_right"])
        if (dynamic[edge]?.includes("tasks")) result[edge] = ["tasks"]
    return result
}

// Old groups retain the user's order and visibility until the first edit per output.
function expand(layout, preferences) {
    const hidden = preferences.hidden_indicators ?? []
    const order = preferences.indicator_order ?? []
    const names = Object.values(layout).reduce((all, zone) => all.concat(zone), [])
    if (!names.includes("indicators") && !names.includes("status_icons")) return layout
    const visible = order.concat(icons.filter(key => !order.includes(key))).filter(key =>
        !hidden.includes(key) && !(hidden.includes("network") && ["wifi","wired","offline"].includes(key)))
    const keyboard = hidden.includes("keyboard") ? [] : ["keyboard"]
    const result = {}
    for (const zone of Object.keys(layout)) {
        const items = []
        for (const name of layout[zone]) {
            if (name === "indicators") items.push(...keyboard, ...visible, "control")
            else if (name === "status_icons") items.push(...visible)
            else if (name === "keyboard") items.push(...keyboard)
            else items.push(name)
        }
        if (items.length) result[zone] = items
    }
    return result
}

// Transient game state follows Control Center, even after moving it between edges.
// With Control Center hidden, use the right side of an already configured edge.
function withGame(layout, active) {
    if (!active) return layout
    const zones = Object.keys(layout).filter(zone => layout[zone].length)
    if (!zones.length) return layout
    const target = zones.find(zone => layout[zone].includes("control"))
        ?? (zones.some(zone => zone.startsWith("top_")) ? "top_right" : "bottom_right")
    const items = (layout[target] ?? []).slice()
    const index = items.indexOf("control")
    items.splice(index < 0 ? items.length : index, 0, "game")
    return Object.assign({}, layout, {[target]: items})
}

// A zone owns one background. The island and transport have their own glass,
// so an island in the middle splits that background into two runs.
function plan(slots, width, natural, gap, inset, button, mediaWidth, outer = gap) {
    const groups = slots.map(names => {
        const index = names.indexOf("island")
        if (index < 0)
            return names.length ? [names] : []
        return [names.slice(0, index), ["island"], names.slice(index + 1)].filter(run => run.length)
    })
    const runs = [].concat(...groups)
    const widths = Object.assign({}, natural)
    const minimum = {
        player: button, weather: button, activities: button, clock: 3 * button, workspaces: button, tasks: 2 * button, tray: 2 * button,
        keyboard: button, ai_usage: button, control: button, notifications: widths.notifications, island: 7 * button
    }
    const names = [].concat(...slots)
    // Attached surfaces need room for two concave shoulders between runs.
    // Item spacing and horizontal padding stay independent of the screen inset.
    const separation = outer === 0 ? gap * 3 : gap
    const fixed = outer * 2 + gap * (names.length - runs.length) + separation * Math.max(0, runs.length - 1) + runs.filter(run => run[0] !== "island").length * inset * 2
    const room = Math.max(0, width - fixed)
    const floor = names.reduce((sum, key) => sum + Math.min(minimum[key] ?? widths[key], widths[key]), 0)
    const transport = mediaWidth > 0 && names.includes("island") && floor + mediaWidth + separation <= room
    const available = room - (transport ? mediaWidth + separation : 0)
    // Line has two independent flanks. Shrink flexible modules only on
    // the crowded side before allowing the middle zone to move off axis.
    const measure = keys => keys.reduce((sum, key) => sum + widths[key], 0)
    function shrink(keys, excess) {
        for (const key of ["tasks", "tray", "activities", "player", "workspaces", "weather", "keyboard", "ai_usage", "clock", "island"]) {
            if (excess <= 0 || !keys.includes(key)) continue
            const reduction = Math.min(excess, Math.max(0, widths[key] - minimum[key]))
            widths[key] -= reduction
            excess -= reduction
        }
        return excess
    }
    if (slots.length === 5 && slots[2].length) {
        const middle = measure(slots[2]) + gap * (slots[2].length - 1)
        const half = Math.floor((width - middle) / 2) - outer
        for (const flank of [slots[0].concat(slots[1]), slots[3].concat(slots[4])])
            shrink(flank, measure(flank) + gap * flank.length - half)
    }
    const excess = shrink(names, measure(names) - available)
    if (excess > 0) {
        const ratio = available / (available + excess)
        for (const name of names)
            widths[name] = Math.floor(widths[name] * ratio)
    }
    if (transport) {
        const column = slots.findIndex(names => names.includes("island"))
        const zone = groups[column]
        const index = zone.findIndex(run => run[0] === "island")
        zone.splice(column === 2 ? index : index + 1, 0, ["transport"])
        widths.transport = mediaWidth
    }
    return {groups, widths, gap, inset, width, outer, separation}
}

// The actual collapsed island width depends on the track title and the limit
// above. Expanded width must never influence allocation (avoids layout loops).
function place(plan, islandWidth) {
    const {groups, gap, inset, width, outer, separation} = plan
    const widths = Object.assign({}, plan.widths, {island: islandWidth})
    const items = {}
    const pills = []
    const padding = run => ["island", "transport"].includes(run[0]) ? 0 : inset
    const measure = run => run.reduce((sum, key) => sum + widths[key], 2 * padding(run)) + (run.length - 1) * gap
    const lengths = groups.map(zone => zone.reduce((sum, run) => sum + measure(run), Math.max(0, zone.length - 1) * separation))
    const mid = (groups.length - 1) / 2
    const last = groups.length - 1
    const spanWithGap = size => size ? size + separation : 0
    const left = outer + spanWithGap(lengths[0])
    const right = width - outer - spanWithGap(lengths[last])
    const low = left + (mid === 2 ? spanWithGap(lengths[1]) : 0)
    const high = right - (mid === 2 ? spanWithGap(lengths[3]) : 0)
    const centered = groups[mid][0]?.[0] === "island" ? islandWidth : lengths[mid]
    const center = Math.max(low, Math.min(Math.round((width - centered) / 2), high - lengths[mid]))
    const starts = [outer, center, width - outer - lengths[last]]
    if (mid === 2) {
        // Clamp the quarter marks against actual neighbours, including
        // layouts with a hidden clock or an empty outer zone.
        const before = Math.max(left, Math.min(Math.round(width / 4 - lengths[1] / 2),
            center - lengths[1] - (lengths[mid] ? separation : 0)))
        const after = Math.min(right - lengths[3], Math.max(Math.round(width * 3 / 4 - lengths[3] / 2),
            lengths[mid] ? center + lengths[mid] + separation : before + spanWithGap(lengths[1])))
        starts.splice(1, 1, before, center, after)
    }
    groups.forEach((zone, i) => {
        let x = starts[i]
        for (const run of zone) {
            const span = measure(run)
            const pill = {x, width: span}
            if (!["island", "transport"].includes(run[0]))
                pills.push(pill)
            let cursor = x + padding(run)
            for (const name of run) {
                items[name] = {x: cursor, width: widths[name], pill}
                cursor += widths[name] + gap
            }
            x += span + separation
        }
    })
    return {items, pills}
}
