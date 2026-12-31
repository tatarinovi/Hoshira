// Время сцены и клипов в мс. Положение наушников измеряем по шкале Headset.On.
var NaomiHeadset = (() => {
    "use strict";
    const on = "Headset.On", off = "Headset.Off";
    const handles = clip => clip === on || clip === off;
    const visible = position => position > 900;
    const seated = position => position >= 3100;

    function position(clip, elapsed, durations) {
        if (clip === on) return elapsed;
        // Обратный ход в motion/library.py опережает линейный на 4 кадра из 156.
        const t = elapsed / durations[off];
        return durations[on] * (1 - t - 4/156 * Math.sin(Math.PI * t) ** 2);
    }

    function reverseTime(at, durations) {
        // Только при развороте на полпути. Ищем ту же позу кистей в Headset.Off.
        let lo = 0, hi = durations[off];
        for (let i = 0; i < 20; i++) {
            const mid = (lo + hi) / 2;
            if (position(off, mid, durations) > at) lo = mid;
            else hi = mid;
        }
        return (lo + hi) / 2;
    }

    function create(durations) {
        if (![on, off].every(key => Number.isFinite(durations[key]) && durations[key] > 0)) return null;
        let clip, started, at = 0, dismissed = false;

        function reset(ignoreMusic = false) {
            clip = undefined;
            at = 0;
            dismissed = ignoreMusic;
        }

        function update({music, headphones}, now, interrupted = false) {
            if (!music) dismissed = false;
            // Ручной выбор остаётся у гардероба до следующего запуска музыки.
            if (headphones === true) reset(!!music);
            if (dismissed) return;

            if (clip) {
                const elapsed = now - started;
                at = elapsed < durations[clip] ? position(clip, elapsed, durations)
                    : clip === on ? durations[on] : 0;
            }
            // Для поглаживания или разговора освобождаем руки. После посадки
            // сохраняем наушники, в том числе до отложенного снятия.
            if (interrupted) at = seated(at) ? durations[on] : 0;
            if (interrupted || at === (music ? durations[on] : 0)) {
                clip = undefined;
                return;
            }

            const next = music ? on : off;
            if (clip !== next) {
                const elapsed = music ? at : at === durations[on] ? 0 : reverseTime(at, durations);
                started = now - elapsed;
                clip = next;
            }
            return {clip, elapsedMs: now - started};
        }

        // При выходе из опоры отсчёт жеста ещё не начинается.
        function needsMotion(music, headphones) {
            if (!music) dismissed = false;
            return !headphones && !dismissed && !!music !== visible(at);
        }

        return {update, reset, needsMotion, get visible() { return visible(at); }};
    }

    return {create, handles, position, reverseTime, visible, seated};
})();

if (typeof module !== "undefined" && module.exports)
    module.exports = NaomiHeadset;
