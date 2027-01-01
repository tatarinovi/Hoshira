// Один экземпляр на видимую сцену. Время и сигналы полностью задаёт вызывающая сторона.
var NaomiBehavior = (() => {
    "use strict";

    const standing = "Standing.Idle";
    const poses = {
        idle: standing, curious: "Cursor.Look", sleepy: "Yawn", listening: standing,
        thinking: "Weight.Shift", speaking: standing, pleased: "Petting", music: "Music.Nod"
    };
    const reactions = {
        Listening: "listening", Thinking: "thinking", Responding: "speaking",
        Happy: "pleased", Surprised: "curious", Sad: "idle", Error: "idle"
    };

    // Проверять только выход персонажа. Неизвестное пространство не считаем пустым.
    function fromShell({link, output, actor, carry, music, pointer, idle, hour, inactiveMs}) {
        const desktop = link?.desktop;
        const space = desktop?.workspaces?.find(w => w.output === output && w.active);
        const emptyDesktop = !!space && space.active_window === null
            && Array.isArray(desktop.windows)
            && !desktop.windows.some(w => w.workspace === space.id);
        return {
            hour,
            inactiveMs: inactiveMs ?? (idle?.tracking && idle.inactivity?.isIdle ? 60000 : 0),
            reaction: link?.naomiChat?.reaction ?? "Idle",
            music: !!music?.listening,
            cursorNear: !!pointer?.present && !!actor?.cursorHere,
            petting: actor?.stroke?.energy > 0,
            busy: !!(carry?.busy || carry?.pressed),
            atEdge: !!actor?.lean?.edge,
            emptyDesktop
        };
    }

    // Однократные жесты в порядке приоритета. Смена условий может прервать жест.
    const gestures = [
        {clip: "Yawn", state: "sleepy", duration: 6000, cooldown: 95000,
            when: i => i.inactiveMs >= (i.hour >= 22 || i.hour < 6 ? 45000 : 180000)},
        {clip: "Edge.Lean", duration: 7000, cooldown: 110000,
            when: i => i.atEdge && i.inactiveMs >= 55000},
        {clip: "Stretch", duration: 7000, cooldown: 120000,
            when: i => i.inactiveMs >= (i.hour >= 6 && i.hour < 10 ? 30000 : 90000)},
        {clip: "Bored", duration: 6000, cooldown: 82000,
            when: i => i.inactiveMs >= (i.emptyDesktop ? 40000 : 75000)},
        {clip: "Turn.90", state: "curious", duration: 6000, cooldown: 65000,
            when: i => i.emptyDesktop && i.inactiveMs >= 22000},
        {clip: "Idle.Lock", duration: 6500, cooldown: 92000,
            when: i => i.hairGesture && i.inactiveMs >= 26000},
        {clip: "Weight.Shift", duration: 6000, cooldown: 36000,
            when: i => i.inactiveMs >= 12000}
    ];

    function create({durationsMs = {}, headset} = {}) {
        let now = -Infinity, started, clip = standing, blendMs = 0, source = {};
        let hoverSince, looked = false, lookUntil = -Infinity, nextLook = -Infinity;
        let gesture, gestureEnd, restUntil = -Infinity;
        const ready = new Map();

        function duration(name, fallback) {
            const ms = durationsMs[name];
            return Number.isFinite(ms) && ms > 0 ? ms : fallback;
        }

        // Сохраняем всю текущую смесь, включая незавершённый предыдущий переход.
        function mix() {
            if (!blendMs || now - started >= blendMs) return {[clip]: 1};
            const t = (now - started) / blendMs;
            const gain = t * t * (3 - 2 * t);
            const weights = {};
            for (const name of Object.keys(source))
                weights[name] = source[name] * (1 - gain);
            weights[clip] = (weights[clip] || 0) + gain;
            return weights;
        }

        function select(state, reason, name = poses[state], elapsedMs) {
            if (name !== clip) {
                source = mix();
                blendMs = elapsedMs > 0 ? 100 : name === standing ? 650 : 320;
                started = now;
                clip = name;
            }
            return {state, clip, reason, elapsedMs: elapsedMs ?? now - started, blendMs,
                weights: mix(), gazeTarget: reason === "cursor"};
        }

        function interrupt() {
            gesture = undefined;
            restUntil = now + 2500;
        }

        function update(input, nowMs) {
            if (!Number.isFinite(nowMs) || nowMs < now)
                throw new RangeError("Время сцены должно быть конечным и не убывать");
            now = nowMs;
            started ??= now;

            const forced = Object.hasOwn(poses, input.forceState);
            const chat = reactions[input.reaction];
            if (input.busy || forced || typeof chat === "string" || input.petting) {
                interrupt();
                headset?.update(input, now, true);
                hoverSince = undefined;
                looked = !!input.cursorNear;
                lookUntil = -Infinity;
                if (input.busy) return select("idle", "busy");
                if (forced) return select(input.forceState, "preview");
                // Эмоция чата сама по себе не означает физического контакта.
                if (typeof chat === "string")
                    return select(chat, input.reaction, chat === "thinking" ? poses.thinking : standing);
                return select("pleased", "petting");
            }

            // Короткий пролёт над фигурой пропускаем. Повтор требует нового наведения.
            if (!input.cursorNear) {
                hoverSince = undefined;
                looked = false;
                lookUntil = -Infinity;
            } else {
                hoverSince ??= now;
                if (!looked && now - hoverSince >= 180 && now >= nextLook) {
                    looked = true;
                    lookUntil = now + duration("Cursor.Look", 5000);
                    nextLook = lookUntil + 3500;
                }
                if (now < lookUntil) {
                    interrupt();
                    headset?.update(input, now, true);
                    return select("curious", "cursor");
                }
            }
            const motion = headset?.update(input, now);
            if (input.music || motion) {
                interrupt();
                return select(input.music ? "music" : "idle", "music", motion?.clip, motion?.elapsedMs);
            }

            if (gesture && (now >= gestureEnd || !gesture.when(input))) {
                gesture = undefined;
                restUntil = now + 8500;
            }
            if (!gesture && now >= restUntil && Number.isFinite(input.inactiveMs)) {
                gesture = gestures.find(g => g.when(input) && now >= (ready.get(g.clip) ?? -Infinity));
                if (gesture) {
                    gestureEnd = now + duration(gesture.clip, gesture.duration);
                    ready.set(gesture.clip, gestureEnd + gesture.cooldown);
                }
            }
            if (gesture)
                return select(gesture.state || "idle", "inactivity", gesture.clip);
            return select("idle", "idle");
        }

        return {update};
    }

    return {create, fromShell};
})();

if (typeof module !== "undefined" && module.exports)
    module.exports = NaomiBehavior;
