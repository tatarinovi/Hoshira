import QtQuick

// Только чтение. Все ссылки предоставляет владелец процесса Hoshira.
QtObject {
    required property var screens
    required property var perch
    required property var panels
    required property bool paused

    readonly property var snapshot: {
        const link = perch?.link;
        const output = perch?.display?.name;
        const blocked = {blocked: true, screens: []};
        if (paused || !perch?.enabled || !output || !link?.ready || link.needsUpdate
            || !link.desktop || link.conceals("naomi", output)) return blocked;

        const displays = screens.filter(s => !!s).map(s => ({
            name: s.name, x: s.x, y: s.y, width: s.width, height: s.height,
            scale: s.devicePixelRatio
        }));
        const display = displays.find(s => s.name === output);
        if (!display) return blocked;

        const view = {
            output, screens: displays, blocked: false,
            fullscreen: perch.fullscreen, overview: perch.overview || !!link.desktop.overview,
            window: null, dock: null, island: null, panels: []
        };
        if (view.fullscreen || view.overview) return view;

        const rect = perch.windowRect;
        if (rect.width > 0 && rect.height > 0)
            view.window = {x: display.x + rect.x, y: display.y + rect.y,
                width: rect.width, height: rect.height};

        for (const panel of panels) {
            if (!panel?.visible || panel.displayName !== output) continue;
            if (panel.modalOpen) return blocked;
            const height = panel.barHeight;
            const y = display.y + (panel.top ? 0 : display.height - height);
            view.panels.push({x: display.x, y, width: display.width, height});
            const pill = panel.placement.items.tasks?.pill;
            if (!panel.top && pill && !panel.covered(pill))
                view.dock = {x: display.x + pill.x, y, width: pill.width, height};
            const island = panel.island;
            if (island)
                view.island = {
                    x: display.x + island.backdrop.offsetX,
                    y: display.y + island.backdrop.offsetY,
                    width: island.width, height: island.height
                };
        }
        return view;
    }
}
