pragma ComponentBehavior: Bound
import QtQuick
import "../design"

Item {
    id: deck
    required property var notices
    required property bool atTop
    required property bool closeLeft
    readonly property int corner: Tokens.corner(21)
    FontMetrics {
        id: bodyMetrics
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
    }
    readonly property int maximumHeight: (124 + 4 * Math.max(0, Tokens.delta)
        + 4 * Math.ceil(bodyMetrics.height)) * 3 + 2 * Tokens.gap
    readonly property var tiles: [first, second, third]
    readonly property bool painted: tiles.some(tile => tile.opacity > 0 || tile.present)
    readonly property var entries: notices.banners
    readonly property bool expanded: hover.hovered || linger.running || tiles.some(tile => tile.dragging)
    property var ordered: []

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered) linger.stop();
            else if (deck.painted) linger.restart();
        }
    }
    // Bridge the transparent space between cards without blocking clicks through the gap.
    Timer { id: linger; interval: 180 }
    onExpandedChanged: pause()
    function pause(value = expanded): void {
        for (const card of entries)
            notices.setBannerPaused(card.key, value);
    }
    Component.onDestruction: if (notices && expanded) pause(false)

    // Keep visual slots stable when a different notification expires or moves to the front.
    function updateCards(): void {
        const next = entries.slice(0, 3).map(entry => tiles.find(tile => tile.entry?.key === entry.key));
        for (let i = 0; i < next.length; i++) {
            if (!next[i]) next[i] = tiles.find(tile => !next.includes(tile));
            next[i].showEntry(entries[i], i);
        }
        for (const tile of tiles) {
            if (!next.includes(tile)) tile.present = false;
        }
        ordered = next;
        pause();
    }
    onEntriesChanged: if (ready) updateCards()
    property bool ready: false
    Component.onCompleted: {
        ready = true;
        updateCards();
    }
    component Tile: NotificationCard {
        id: tile
        notices: deck.notices
        closeLeft: deck.closeLeft
        radius: deck.corner
        folded: depth > 0 && !deck.expanded
        width: deck.width - (folded ? depth * 16 : 0)
        readonly property real expandedHeight: Math.min(natural, Math.max(0, (deck.height - 2 * Tokens.gap) / 3))
        height: folded ? deck.ordered[0]?.expandedHeight ?? expandedHeight : expandedHeight
        readonly property real distance: folded ? depth * 8
            : deck.ordered.slice(0,depth).reduce((y,tile) => y + tile.expandedHeight + Tokens.gap, 0)
        y: deck.atTop ? distance : deck.height - height - distance
        z: 3 - depth
        Behavior on y { enabled: tile.opacity > 0.1; NumberAnimation { duration: Tokens.bannerShift; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: tile.opacity > 0.1; NumberAnimation { duration: Tokens.bannerShift; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: tile.opacity > 0.1; NumberAnimation { duration: Tokens.bannerShift; easing.type: Easing.OutCubic } }
    }
    Tile { id: first }
    Tile { id: second }
    Tile { id: third }
}
