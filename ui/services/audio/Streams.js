.import "../../i18n/Tr.js" as Tr
// Streams are identified by their direction in the graph. A sink monitor
// (screen recording, visualizer, peak meter) is not a microphone.
function activeStreams(links, active, capture) {
    const streams = new Set();
    for (const link of links) {
        if (link.state !== active) continue;
        const node = capture ? link.target : link.source;
        if (!node?.audio || !node.isStream || !node.ready) continue;
        if (capture && (!link.source?.audio || link.source.isSink || link.source.isStream)) continue;
        streams.add(node);
    }
    return Array.from(streams);
}

function groupStreams(nodes, lookup, iconPath) {
    const groups = new Map();
    for (const node of nodes) {
        const props = node.properties;
        const id = (props["application.id"] || "").replace(/\.desktop$/, "");
        const app = props["application.name"];
        const binary = props["application.process.binary"]?.split("/").pop();
        const entry = (id && lookup(id)) || (app && lookup(app)) || (binary && lookup(binary));
        const name = entry?.name || app || binary || node.description || node.name || id || Tr.t("streams.stream") + node.id;
        const key = (entry?.id || id || name).toLowerCase();
        if (!groups.has(key))
            groups.set(key, {key, name, icon: "", nodes: []});
        const group = groups.get(key);
        if (!group.icon)
            group.icon = iconPath(entry?.icon) || iconPath(props["application.icon-name"]) || iconPath(binary) || "";
        group.nodes.push(node);
    }
    return Array.from(groups.values()).sort((a, b) => a.name.localeCompare(b.name));
}
