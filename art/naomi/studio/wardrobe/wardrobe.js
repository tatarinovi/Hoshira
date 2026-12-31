const NaomiWardrobe=(() => {
    const outfits = Object.freeze({eclipse: '10 Eclipse', home: '13 Home', nova: '13 Nova', lunaria: '14 Lunaria', afterglow: '15 Afterglow', basic: '18 Base outfit'});
    const accessories = Object.freeze({
        ears: '04 Cat ears',
        headphones: '12 Headphones',
        clips: '11 Clips',
    });
    const defaultAccent = '#d592e2';

    function requestedOutfit({outfit = 'auto', hour = new Date().getHours()} = {}) {
        if (outfit === 'auto') {
            return Number.isFinite(hour) && hour >= 0 && hour < 24 && (hour >= 22 || hour < 7)
                ? 'home' : 'eclipse';
        }
        return typeof outfit === 'string' && Object.hasOwn(outfits, outfit) ? outfit : 'eclipse';
    }

    function color(value) {
        return typeof value === 'string' && /^#[\da-f]{6}$/i.test(value)
            ? value.toLowerCase() : defaultAccent;
    }

    // В просмотрщике всегда присутствует базовый костюм Eclipse.
    function resolve(options = {}, available = ['eclipse']) {
        const requested = requestedOutfit(options);
        const optionsSet = new Set(available);
        const outfit = requested==='home' && optionsSet.has('afterglow') ? 'afterglow' :
            optionsSet.has(requested) ? requested : 'eclipse';
        const accent = options.accent === 'wallpaper' ? options.wallpaperAccent : options.accent;
        const result = {outfit, accent: color(accent)};
        for (const id of Object.keys(accessories)) result[id] = options[id] === true;
        return result;
    }

    // В RC5 светлая тесьма и тёмная ткань используют общий меш.
    // Проверяем исходный Pigment до интерполяции и до перекраски.
    function isAccent(name, [r, g, b]) {
        return name.startsWith('Eclipse.') && b > 0.35 && r > 0.32 && g < r * 0.62;
    }

    function linearRGB(hex) {
        return [1, 3, 5].map(i => {
            const c = parseInt(hex.slice(i, i + 2), 16) / 255;
            return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
        });
    }

    const lilac = linearRGB(defaultAccent);
    function accentScale(hex) {
        return linearRGB(color(hex)).map((v, i) => v / lilac[i]);
    }

    return Object.freeze({outfits, accessories, defaultAccent, requestedOutfit, resolve,
                          isAccent, accentScale});
})();

if (typeof module !== 'undefined' && module.exports) module.exports = NaomiWardrobe;
