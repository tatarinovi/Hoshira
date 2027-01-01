pragma ComponentBehavior: Bound
import QtQuick

// Снимок для NaomiSpace. Геометрия NaomiPerch и EdgePanel задана относительно
// выхода. Передаём только выбранный экран в глобальных логических координатах.
QtObject {
    required property var source
    required property var panels
    required property bool paused

    readonly property var snapshot: {
        const blocked = {blocked: true, screens: [], emptyDesktop: false};
        const link = source?.link;
        const display = source?.display;
        const output = display?.name;
        if (paused || !source?.enabled || !output || !link?.ready || link.needsUpdate
            || !link.desktop || link.conceals("naomi", output)) return blocked;

        const desktop = link.desktop;
        const space = desktop.workspaces?.find(ws => ws.output === output && ws.active);
        if (!space || !Array.isArray(desktop.windows)) return blocked;
        const screen = {name: output, x: display.x, y: display.y, width: display.width,
            height: display.height, scale: display.devicePixelRatio};
        const view = {
            output, screens: [screen], blocked: false, emptyDesktop: false,
            fullscreen: source.fullscreen, overview: source.overview || !!desktop.overview,
            window: null, windowId: null, dock: null, island: null, panels: []
        };
        if (view.fullscreen || view.overview) return view;

        const rect = source.windowRect;
        const selected = space.active_window;
        const current = desktop.windows.filter(w => w.workspace === space.id);
        view.emptyDesktop = selected === null && !current.length;
        // При закрытии окна потоки событий Core и NaomiPerch могут разойтись
        // на один кадр. Не оставляем опору от уже закрытого окна.
        if (selected != null && current.some(w => w.id === selected)
            && rect.width > 0 && rect.height > 0) {
            view.windowId = selected;
            view.window = {x: screen.x + rect.x, y: screen.y + rect.y,
                width: rect.width, height: rect.height};
        }

        for (const panel of panels) {
            if (!panel?.visible || panel.displayName !== output) continue;
            if (panel.modalOpen) return blocked;
            // Край капсулы смещён от эксклюзивной зоны на внешний отступ.
            const inset = panel.capsules ? panel.plan.inset : 0;
            const height = panel.barHeight - 2 * inset;
            const y = screen.y + (panel.top ? inset : screen.height - inset - height);
            view.panels.push({x: screen.x, y: panel.top ? screen.y : y, width: screen.width, height: height + inset});
            const pill = panel.placement.items.tasks?.pill;
            if (!panel.top && pill && pill.width > 0 && !panel.covered(pill))
                view.dock = {x: screen.x + pill.x, y, width: pill.width, height};
            const island = panel.island;
            if (island?.visible)
                view.island = {x: screen.x + island.backdrop.offsetX, y: screen.y + island.backdrop.offsetY,
                    width: island.width, height: island.height};
        }
        return view;
    }
}
