.pragma library
.import "../i18n/Tr.js" as Tr

function resolution(mode) {
    return mode ? mode.width + " × " + mode.height : "";
}

function spec(mode) {
    return mode.width + "x" + mode.height + "@" + (mode.refresh_mhz / 1000).toFixed(3);
}

function hz(mode) {
    return (mode.refresh_mhz / 1000).toString().replace(".", ",") + Tr.t("common.hertz");
}

function chooseMode(modes, requested) {
    if (!modes.length) return null;
    const automatic = modes.find(m => m.current) ?? modes.find(m => m.preferred) ?? modes[0];
    if (!requested) return automatic;
    const pixels = m => m.width * m.height;
    if (requested === "highest_refresh")
        return modes.slice().sort((a,b) => b.refresh_mhz - a.refresh_mhz || pixels(b) - pixels(a))[0];
    if (requested === "highest_resolution")
        return modes.slice().sort((a,b) => pixels(b) - pixels(a) || b.refresh_mhz - a.refresh_mhz)[0];
    const match = /^(\d+)x(\d+)(?:@(\d+(?:\.\d+)?))?$/.exec(requested);
    if (!match) return automatic;
    const options = modes.filter(m => m.width === Number(match[1]) && m.height === Number(match[2]));
    if (!options.length) return automatic;
    if (!match[3]) return options.find(m => m.current) ?? options[0];
    // Integer requests such as @165 can correspond to a 164.999 Hz mode.
    const distance = m => Math.abs(m.refresh_mhz - Number(match[3]) * 1000);
    return options.sort((a,b) => distance(a) - distance(b))[0];
}

function monitor(output, source, keys) {
    const find = name => name && keys.find(k => k.toLowerCase() === name.toLowerCase());
    // Umbriel matches the monitor identity before the physical connector.
    const key = find(output.config_name) || find(output.name) || output.name;
    // During a local reset, the running compositor still reports the old value.
    const saved = source.snapshot?.local?.output?.[key];
    const read = (field, live, initial = live) =>
        source.get(["output",key,field], saved?.[field] === undefined ? live : initial);
    const modes = (output.modes ?? []).filter(m => m.width > 0 && m.height > 0 && m.refresh_mhz > 0);
    const preferred = modes.find(m => m.preferred);
    const mode = chooseMode(modes, read("mode", "", preferred ? spec(preferred) : ""));
    const scale = read("scale", output.scale || 1, 1);
    const transform = read("transform", output.transform || "normal", "normal");
    const swap = transform.endsWith("90") || transform.endsWith("270");
    const w = mode ? Math.round((swap ? mode.height : mode.width) / scale) : output.logical_size?.width ?? 0;
    const h = mode ? Math.round((swap ? mode.width : mode.height) / scale) : output.logical_size?.height ?? 0;
    const [x,y] = read("position", [output.position?.x ?? 0, output.position?.y ?? 0]);
    return {name:output.name, key, modes, mode, scale, transform, x, y, w, h, right:x+w, bottom:y+h,
            enabled:read("enabled",output.enabled,true), model:(output.model || "").trim(), powered:output.powered,
            startup:read("focus_at_startup",false), vrr:read("vrr","disabled"), adaptive:output.adaptive_sync};
}

function overlaps(a,b) {
    return a.x < b.right && b.x < a.right && a.y < b.bottom && b.y < a.bottom;
}

function snapped(rect, others, dx, dy, threshold) {
    let x = rect.x + dx, y = rect.y + dy;
    let sx = x, sy = y, nearX = threshold, nearY = threshold;
    for (const r of others) {
        for (const edge of [r.x, r.right - rect.w, r.right, r.x - rect.w]) {
            if (Math.abs(x - edge) < nearX) { sx = edge; nearX = Math.abs(x - edge); }
        }
        for (const edge of [r.y, r.bottom - rect.h, r.bottom, r.y - rect.h]) {
            if (Math.abs(y - edge) < nearY) { sy = edge; nearY = Math.abs(y - edge); }
        }
    }
    return [sx,sy].map(n => Math.max(-100000, Math.min(100000, Math.round(n))));
}
