// Pick a single monitor. Keep the deck pinned there until it empties or loses its output.
function choose(outputs, layouts, pinned, active, primary) {
    const ordered = [...new Set([pinned, active, primary, ...outputs])].filter(name => outputs.includes(name));
    for (const module of ["notifications", "control", "indicators", "island"]) {
        for (const output of ordered) {
            const layout = layouts[output] ?? layouts["*"] ?? {};
            const zone = Object.keys(layout).find(key => layout[key].includes(module));
            if (zone) return { output, zone };
        }
    }
    return { output: ordered[0] ?? "", zone: "top_right" };
}
