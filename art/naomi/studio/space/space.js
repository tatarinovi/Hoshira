// Глобальные логические координаты. Начало фигуры — середина между ступнями.
var NaomiSpace = (function () {
    "use strict"

    function valid(box) {
        return box && Number.isFinite(box.x) && Number.isFinite(box.y)
            && Number.isFinite(box.width) && Number.isFinite(box.height)
            && box.width > 0 && box.height > 0
    }

    function create(options = {}) {
        const {width = 100, height = 180} = options
        if (!valid({x: 0, y: 0, width, height})) throw new RangeError("Invalid figure size")
        const half = width / 2
        let previous = null

        function hide(screen) {
            previous = null
            return {x: 0, y: 0, visible: false, support: "none", moving: false, target: null, screen}
        }

        function update(snapshot, dtSeconds) {
            const screen = snapshot?.screens?.find(s => s.name === snapshot.output)
            if (!valid(screen)) return hide(null)
            if (snapshot.blocked || snapshot.fullscreen || snapshot.overview) return hide(screen)

            const right = screen.x + screen.width
            const bottom = screen.y + screen.height
            const panels = (snapshot.panels ?? []).filter(valid)
            const obstacles = panels.concat([snapshot.window, snapshot.dock, snapshot.island]).filter(valid)
            const floor = panels.reduce((y, panel) =>
                panel.y + panel.height >= bottom ? Math.min(y, panel.y) : y, bottom)

            function safe(x, y) {
                return x >= screen.x + half && x <= right - half
                    && y >= screen.y + height && y <= bottom
                    && !obstacles.some(b => x > b.x - half && x < b.x + b.width + half
                        && y > b.y && y < b.y + b.height + height)
            }

            // Самая правая свободная точка лежит на границе опоры или препятствия.
            function stand(support, left, end, y) {
                const low = Math.max(screen.x, left) + half
                const high = Math.min(right, end) - half
                let x = high
                if (!safe(x, y)) {
                    x = -Infinity
                    for (const box of obstacles) {
                        const candidate = box.x - half
                        if (candidate <= high && candidate > x && safe(candidate, y)) x = candidate
                    }
                }
                return x >= low ? {support, x, y} : null
            }

            function edge(name, box) {
                return valid(box) && stand(name, box.x, box.x + box.width, box.y)
            }

            const goal = edge("window", snapshot.window) || edge("dock", snapshot.dock)
                || stand("floor", screen.x, right, floor)
            if (!goal) return hide(screen)

            let {x, y} = goal
            if (previous && previous.output === screen.name) {
                const dt = Number.isFinite(dtSeconds) ? Math.max(0, Math.min(dtSeconds, 0.1)) : 0
                const decay = Math.exp(-12 * dt)
                const px = x + (previous.x - x) * decay
                const py = y + (previous.y - y) * decay
                // При смене геометрии приоритет у свободного места. Например,
                // растущее вверх окно сразу поднимает стопы, сохраняя шаг по X.
                if (safe(px, py)) {
                    x = px
                    y = py
                } else if (safe(px, y)) {
                    x = px
                } else if (safe(x, py)) {
                    y = py
                }
                if (Math.abs(x - goal.x) < 0.1 && Math.abs(y - goal.y) < 0.1) {
                    x = goal.x
                    y = goal.y
                }
            }
            previous = {x, y, output: screen.name}
            return {x, y, visible: true, support: goal.support, screen,
                moving: x !== goal.x || y !== goal.y, target: {x: goal.x, y: goal.y}}
        }

        return {update}
    }

    // Dock.Rest уже содержит шаги корня. Для всего Action нужна одна
    // неподвижная система координат и свободный коридор над кромкой дока.
    function dockRoute(snapshot) {
        const output = snapshot?.output
        const screen = output && Array.isArray(snapshot.screens)
            ? snapshot.screens.find(s => s?.name === output) : null
        const hidden = {visible: false, screen: valid(screen) ? screen : null, originX: 0, floorY: 0, px: 0}
        if (!valid(screen) || snapshot.blocked || snapshot.fullscreen || snapshot.overview)
            return hidden

        const {dock, panels = []} = snapshot
        if (!valid(dock) || !Array.isArray(panels)) return hidden

        // Границы проекции в метрах при фронтальной камере.
        const px = 150, restMin = 1.20, restMax = 3.22
        const originX = dock.x + dock.width / 2 - (restMin + restMax) * px / 2
        const floorY = dock.y
        const left = originX - .34 * px, right = originX + restMax * px
        const top = floorY - 1.82 * px
        if (originX + restMin * px < dock.x || right > dock.x + dock.width
            || left < screen.x || right > screen.x + screen.width
            || top < screen.y || floorY >= screen.y + screen.height) return hidden

        for (const box of [...panels, snapshot.window, snapshot.island]) {
            if (box == null) continue
            if (!valid(box) || (box.x < right && box.x + box.width > left
                && box.y < floorY && box.y + box.height > top)) return hidden
        }
        return {visible: true, screen, originX, floorY, px}
    }

    function demo(system) {
        const screens = [
            {name: "DP-1", x: -1536, y: 96, width: 1536, height: 864, scale: 1.25},
            {name: "eDP-1", x: 0, y: -64, width: 1280, height: 800, scale: 1.5}
        ]
        const s = screens[system === "umbriel" ? 1 : 0]
        const bottom = s.y + s.height - 56
        return {
            screens, output: s.name, fullscreen: false, overview: false, blocked: false,
            window: {x: s.x + 96, y: s.y + 420, width: s.width - 336, height: 280},
            dock: {x: s.x + s.width / 2 - 240, y: bottom, width: 480, height: 56},
            island: {x: s.x + s.width / 2 - 176, y: s.y + 8, width: 352, height: 40},
            panels: [
                {x: s.x, y: s.y, width: s.width, height: 56},
                {x: s.x, y: bottom, width: s.width, height: 56}
            ]
        }
    }

    return {create, demo, dockRoute}
})()

if (typeof module !== "undefined") module.exports = NaomiSpace
