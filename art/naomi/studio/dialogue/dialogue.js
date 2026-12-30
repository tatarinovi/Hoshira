// Обычный JS для студии, QML и автономных проверок. Все часы задаёт вызывающий код.
var NaomiDialogue = (function () {
    "use strict";

    const visemes = "AIEUOMF";
    const clamp = x => Math.min(1, Math.max(0, x));
    const signed = x => Number.isFinite(x) ? Math.max(-1, Math.min(1, x)) : 0;
    const smooth = x => x * x * (3 - 2 * x);

    // Драйверы master/face/naomi_face.py. Нулевой вес сбрасывает ключ,
    // null оставляет его под управлением анимации тела или аксессуара.
    function weight(mesh, target, c) {
        if (mesh.startsWith("Eye.")) {
            const side = mesh.slice(-1);
            if (side !== "L" && side !== "R") return null;
            const smile = c["Face.SoftSmile"] || 0, content = c["Face.Content"] || 0;
            const surprise = c["Face.Surprised"] || 0;
            if (mesh.startsWith("Eye.Brow.")) {
                const lift = c["Brow.Lift." + side] || 0, tilt = c["Brow.Tilt." + side] || 0;
                switch (target) {
                case "BrowUp." + side: return clamp(lift + .86 * surprise + .19 * content + .08 * smile);
                case "BrowDown." + side: return clamp(-lift);
                case "BrowInnerUp." + side: return clamp(tilt);
                case "BrowInnerDown." + side: return clamp(-tilt);
                default: return null;
                }
            }
            const left = c["Face.Wink.L"] || 0, right = c["Face.Wink"] || 0;
            const happy = clamp(content + (side === "L" ? left : right));
            const blink = Math.min(1 - happy, (c["Face.Blink"] || 0) + (c["Lid.Close." + side] || 0));
            const open = Math.max(0, 1 - happy - blink);
            const wide = clamp(surprise + (c["Lid.Wide." + side] || 0)) * open;
            const x = c["Gaze.X"] || 0, z = c["Gaze.Z"] || 0;
            const scale = open / Math.max(1, Math.abs(x) + Math.abs(z));
            switch (target) {
            case "Blink." + side: return blink;
            case "Content." + side: return happy;
            case "EyeWide." + side: return wide;
            case "CheekLift." + side: return clamp(smile + left + right) * (open - wide);
            case "PupilArc": return 4 * open * (1 - open);
            case "LookLeft": return clamp(x) * scale;
            case "LookRight": return clamp(-x) * scale;
            case "LookUp": return clamp(z) * scale;
            case "LookDown": return clamp(-z) * scale;
            default: return null;
            }
        }
        const skin = mesh === "Skin.CrownToFeet";
        if (skin && target !== "JawOpen") return null;
        if (!skin && !/^Accent\.(Smile|Mouth|Vermilion|LipLight)$/.test(mesh)) return null;
        const neutral = (c["Face.Neutral"] || 0) + (c["Face.Blink"] || 0);
        const smile = (c["Face.SoftSmile"] || 0) + (c["Face.Content"] || 0)
            + (c["Face.Wink"] || 0) + (c["Face.Wink.L"] || 0);
        const jaw = c["Jaw.Open"] || 0;
        const a = c["Viseme.A"] || 0, i = c["Viseme.I"] || 0, e = c["Viseme.E"] || 0;
        const u = c["Viseme.U"] || 0, o = (c["Viseme.O"] || 0) + (c["Face.Surprised"] || 0);
        const m = c["Viseme.M"] || 0, f = c["Viseme.F"] || 0;
        const total = Math.max(1, neutral + smile + jaw + a + i + e + u + o + m + f);
        const open = (jaw + .833*a + .217*i + .444*e + .378*u + .717*o + .139*f) / total;
        switch (target) {
        case "Neutral": return neutral / total;
        case "SoftSmile": return smile / total;
        case "JawOpen": return skin ? open : jaw / total;
        case "LipRoll": return Math.min(1, 5 * open * (1 - open));
        case "Viseme.O": return o / total;
        default: return /^Viseme\.[AIEUOMF]$/.test(target) ? (c[target] || 0) / total : null;
        }
    }

    // Длительности в мс. Смычка губ и фрикативы короче ударных гласных.
    const sounds = [
        ["аaя", "A", 115, .73], ["иыiy", "I", 95, .82], ["еэe", "E", 98, .76],
        ["уюuw", "U", 103, .76], ["оёo", "O", 111, .77],
        ["мбпmbp", "M", 76, .94], ["вфvf", "F", 73, .78]
    ];
    function cue(ch) {
        for (const sound of sounds) if (sound[0].includes(ch)) return sound;
        if (/[a-zа-щыэ-я0-9]/.test(ch)) return ["", "I", 53, .27];
        if (/[.!?…\n。！？]/.test(ch)) return ["", "", 360, 0];
        if (/[,;:–—，]/.test(ch)) return ["", "", 183, 0];
        if (/\s/.test(ch)) return ["", "", 60, 0];
        return null;
    }

    function pose(state, gazeX, gazeZ, now, reaction) {
        const t = now * .001;
        let lift = 0, tilt = 0, asymmetry = 0, wide = 0, close = 0;
        const c = {
            "Face.Neutral": 0, "Face.SoftSmile": 0, "Face.Blink": 0,
            "Face.Content": 0, "Face.Surprised": 0, "Face.Wink": 0, "Face.Wink.L": 0,
            "Jaw.Open": 0
        };
        for (const key of visemes) c["Viseme." + key] = 0;
        switch (state) {
        case "curious": lift = .24; asymmetry = .19; wide = .19; break;
        case "sleepy": close = .54 + .09 * Math.sin(t * 1.4); tilt = .14; gazeZ -= .21; break;
        case "listening": lift = .19; wide = .09; c["Face.SoftSmile"] = .26; break;
        case "thinking": tilt = -.22; asymmetry = .09; gazeX += .29; gazeZ += .23; c["Face.Neutral"] = .62; break;
        case "speaking": lift = .13 + .09 * Math.sin(4.4 * t); c["Face.SoftSmile"] = .12; break;
        case "pleased": c["Face.Content"] = .38; c["Face.SoftSmile"] = .62; break;
        case "music": close = .24 + .14 * Math.sin(3.4 * t); c["Face.SoftSmile"] = .51; break;
        }
        if (reaction === "Surprised") c["Face.Surprised"] = .64;
        if (reaction === "Sad" || reaction === "Error") {
            tilt = .62;
            gazeZ -= .34;
            close = .22;
            c["Face.SoftSmile"] = 0;
            c["Face.Neutral"] = .94;
        }
        // Естественное моргание не меняет форму рта при произнесении гласных.
        const phase = now % 11900;
        const dt = phase < 4100 ? phase - 2410 : phase < 8000 ? phase - 5760 : phase - 10080;
        const blink = smooth(clamp(Math.min(dt / 82, (221 - dt) / 123)));
        c["Gaze.X"] = signed(gazeX + .045 * Math.sin(t * 1.63));
        c["Gaze.Z"] = signed(gazeZ + .022 * Math.sin(t * 2.17));
        for (const side of "LR") {
            c["Lid.Close." + side] = close + (1 - close) * blink;
            c["Lid.Wide." + side] = wide;
            c["Brow.Lift." + side] = lift + (side === "L" ? asymmetry : -asymmetry);
            c["Brow.Tilt." + side] = tilt;
        }
        return c;
    }

    function allowed(chat) {
        return chat && chat.masked === false && chat.quickBlocked === false && !chat.secured
            && chat.available !== false && chat.onDesktop !== false && chat.canReact === true
            && chat.persona && chat.persona.reactions === true
            && chat.persona.enabled === true && chat.persona.integration === "system";
    }

    function create() {
        let queue = [], cursor = 0, pending = null, received = 0, fromChat = false;
        function cancel() {
            queue = [];
            cursor = 0;
            pending = null;
            received = 0;
            fromChat = false;
        }
        function append(text, now) {
            if (typeof text !== "string" || !text.length) return;
            if (cursor > 128) {
                queue = queue.slice(cursor - 1);
                cursor = 1;
            }
            let last = queue[queue.length - 1];
            if (last && last.end < now) {
                queue = [];
                cursor = 0;
                last = null;
            }
            for (const ch of text.slice(0, 32768).toLowerCase()) {
                if (queue.length >= 8192) break;
                const sound = cue(ch);
                if (!sound) continue;
                const [, key, duration, gain] = sound;
                if (!key && !last) continue;
                if (!key && !last.key) {
                    last.end = Math.max(last.end, last.start + duration);
                    continue;
                }
                const start = last ? Math.max(now, last.end) : now;
                last = {key, gain, start, end:start + duration};
                queue.push(last);
            }
        }
        function say(text, now) {
            cancel();
            append(text, now);
        }

        // Служба последовательно отдаёт фрагменты одного ответа без id в delta.
        function receive(item, chat, now) {
            if (!allowed(chat)) return cancel();
            const row = item.message;
            switch (item.event) {
            case "started":
                cancel();
                if (row && row.role === "assistant" && row.status === "pending" && row.id != null) {
                    pending = row.id;
                    fromChat = true;
                }
                break;
            case "delta":
                if (pending !== null && typeof item.text === "string") {
                    append(item.text, now);
                    received += item.text.length;
                }
                break;
            case "finished":
                if (pending === null || !row || row.id !== pending) return;
                if (row.role !== "assistant" || row.status !== "ok") return cancel();
                if (typeof row.text === "string") append(row.text.slice(received), now);
                pending = null;
                if (!queue.length) fromChat = false;
                break;
            case "opened":
            case "cleared":
            case "error":
                cancel();
            }
        }

        function update(input, now) {
            const blocked = input.masked || ((fromChat || "chat" in input) && !allowed(input.chat));
            if (blocked) cancel();
            while (cursor < queue.length && now >= queue[cursor].end) ++cursor;
            if (cursor === queue.length && cursor > 0) {
                queue = [];
                cursor = 0;
                if (pending === null) fromChat = false;
            }
            const cue = queue[cursor];
            const reaction = !blocked && input.chat && input.chat.reaction;
            let state = input.state || "idle";
            if (reaction === "Listening") state = "listening";
            if (reaction === "Thinking") state = "thinking";
            if (reaction === "Responding" && pending !== null) state = "speaking";
            if (reaction === "Happy") state = "pleased";
            if (reaction === "Surprised") state = "curious";
            if (reaction === "Sad" || reaction === "Error") state = "listening";
            if (cue) state = "speaking";
            if (blocked) state = "idle";
            const controls = pose(state, signed(input.gazeX), signed(input.gazeZ), now, cue ? "" : reaction);
            if (cue && cue.key) {
                // Перекрёстное затухание соседних визем, плавный выход в паузу.
                const u = clamp((now - cue.start) / (cue.end - cue.start));
                const other = queue[cursor + (u < .5 ? -1 : 1)];
                const edge = clamp((Math.abs(u - .5) - .15) / .35);
                const blend = other && other.key;
                const mix = smooth(blend ? edge * .5 : edge);
                controls["Viseme." + cue.key] = cue.gain * (1 - mix);
                if (blend) controls["Viseme." + other.key] += other.gain * mix;
            }
            return {state, speaking:!!cue, controls};
        }
        return {say, append, cancel, receive, update};
    }
    return {create, weight, allowed};
})();
if (typeof module !== "undefined") module.exports = NaomiDialogue;
