.pragma library

const order = ["date", "weather", "record", "update", "assistant", "tasks", "track"];

// Preserve task identities and their order inside the notifications group.
function available(settings, sources) {
    const result = [];
    for (const key of settings?.order ?? order) {
        if (settings?.hidden?.includes(key)) continue;
        if (key === "tasks") {
            if (sources.kitty) result.push("kitty");
            for (const entry of sources.tasks) result.push("task:" + entry.key);
        } else if (sources[key]) result.push(key);
    }
    return result;
}

function taskStep(entry) {
    if (!entry) return null;
    return {current: entry.percent ?? 0, total: Number.isInteger(entry.percent) ? 100 : 0, percent: true};
}
