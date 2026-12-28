// Only accept synchronized lines for the selected track.
function fromYandex(snapshot) {
    const data = snapshot?.lyrics
    if (!data?.synced || !data.trackId || String(data.trackId) !== String(snapshot.trackId) || !Array.isArray(data.lines))
        return []
    return data.lines.filter(line => Number.isFinite(line?.time) && line.time >= 0 && typeof line.text === "string")
                     .sort((a,b) => a.time - b.time)
}

function fromMpris(metadata) {
    const raw = metadata?.["xesam:asText"]
    if (typeof raw !== "string" || raw.length > 512000) return []
    const result = []
    const offset = Number(raw.match(/\[offset:([+-]?\d+)\]/i)?.[1] || 0) / 1000
    for (const row of raw.split(/\r?\n/)) {
        const tags = /^\s*((?:\[\d{1,3}:[0-5]\d(?:[.:]\d{1,3})?\])+)(.*)$/.exec(row)
        if (!tags) continue
        const stamps = /\[(\d+):(\d+)(?:[.:](\d+))?\]/g
        let hit
        while ((hit = stamps.exec(tags[1])) !== null) {
            const seconds = Number(hit[1]) * 60 + Number(hit[2]) + Number("0." + (hit[3] || 0))
            result.push({time: Math.max(0, seconds - offset), text: tags[2].trim()})
        }
    }
    return result.sort((a,b) => a.time - b.time)
}

function indexAt(lines, position) {
    let low = 0, high = lines.length
    while (low < high) {
        const middle = (low + high) >>> 1
        if (lines[middle].time <= position) low = middle + 1
        else high = middle
    }
    return low - 1
}

// Only the compact display reads ahead. All timestamps are in media seconds.
function compactTiming(lines, position, duration) {
    const time = position + 0.5
    const index = indexAt(lines, time)
    const start = lines[index]?.time ?? 0
    const next = lines[index + 1]?.time
    const end = next ?? (duration > start ? duration : start + 4)
    return {index, next, remaining: Math.max(0, end - time),
        fraction: index < 0 ? 0 : Math.min(1, (time - start) / (end - start))}
}

// Same title, artist overlap and duration tolerance as the Nayori lookup.
function matchLrc(items, title, artist, duration) {
    const key = value => String(value || "").toLowerCase().replace(/[\s.,:;!?'"()_-]+/g, "")
    const artists = name => String(name || "").split(/,|;| & | feat\.? | ft\.? /i).map(key).filter(Boolean)
    const wanted = artists(artist)
    if (!Array.isArray(items) || !key(title) || !wanted.length) return []
    for (const item of items) {
        if (key(item?.trackName) !== key(title) || !artists(item.artistName).some(name => wanted.includes(name))
                || !(item.duration > 0) || Math.abs(item.duration - duration) > Math.max(3, duration * 0.02)) continue
        const rows = fromMpris({"xesam:asText":item.syncedLyrics})
        if (rows.some(row => row.text && row.time < duration)) return rows
    }
    return []
}

// Match the last eligible display row even for duplicate or unordered timestamps.
function timeline(rows) {
    const index = []
    rows.forEach((row, i) => {
        const time = row?.time
        if (!Number.isFinite(time) || time < 0) return
        while (index.length && index[index.length - 1].time >= time) index.pop()
        index.push({time, row: i})
    })
    return index
}
