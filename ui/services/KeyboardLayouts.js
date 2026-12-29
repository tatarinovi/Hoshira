.pragma library

// Only expose a transition from a confirmed keyboard snapshot.
function nextIndex(desktop) {
    const count = desktop?.keyboard_layouts?.length ?? 0;
    const current = desktop?.keyboard_index;
    return count > 1 && Number.isInteger(current) && current >= 0 && current < count
        ? (current + 1) % count : -1;
}

function nextOnly(link) {
    return link.umbriel && link.desktop?.keyboard_can_set !== true;
}

function choose(link, index) {
    const next = nextIndex(link.desktop);
    if (!link.ready || link.needsUpdate || next < 0 || !Number.isInteger(index)
        || index < 0 || index >= link.desktop.keyboard_layouts.length
        || index === link.desktop.keyboard_index || (nextOnly(link) && index !== next)) return;
    link.send({v:1, op:"switch_layout", index:index});
}
