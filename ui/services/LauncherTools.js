.pragma library

// Grammar limited to decimal numbers, signed atoms and binary arithmetic.
// No script interpreter, property lookups or calls into the host.
function calculate(input) {
    const source = input.trim().replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-");
    if (!source) return { error: "Введите пример, например =2560/2" };
    if (source.length > 256) return { error: "Слишком длинное выражение" };
    const tokens = source.match(/\d+(?:\.\d+)?|\.\d+|\S/g);
    let index = 0;
    function checked(value) {
        if (!Number.isFinite(value) || Math.abs(value) > 9007199254740991)
            throw "Результат выходит за диапазон калькулятора";
        return value;
    }
    function atom() {
        const token = tokens[index++];
        if (token === "+" || token === "-") return token === "-" ? -atom() : atom();
        if (token === "(") {
            const value = sum();
            if (tokens[index++] !== ")") throw "Не хватает закрывающей скобки";
            return value;
        }
        if (!token || !/^[\d.]+$/.test(token) || token === ".") throw "Ожидается число или скобка";
        return checked(Number(token));
    }
    function product() {
        let result = atom();
        while (tokens[index] === "*" || tokens[index] === "/") {
            const op = tokens[index++];
            const value = atom();
            if (op === "/" && value === 0) throw "На ноль делить нельзя";
            result = checked(op === "*" ? result * value : result / value);
        }
        return result;
    }
    function sum() {
        let result = product();
        while (tokens[index] === "+" || tokens[index] === "-") {
            const op = tokens[index++];
            const value = product();
            result = checked(op === "+" ? result + value : result - value);
        }
        return result;
    }
    try {
        const value = sum();
        if (index !== tokens.length) throw "Проверьте числа, скобки и знаки действий";
        const text = String(Number.isInteger(value) ? value : Number(value.toPrecision(15)));
        return { title: text, copy: text, detail: "Скопировать результат", symbol: "=" };
    } catch (error) {
        return { error: String(error) };
    }
}

// A small, searchable local vocabulary. First items are also the empty-query defaults.
const symbols = [
    ["🦊", "Лиса", "лисичка рыжая fox hoshira sorae"], ["❤️", "Сердце", "любовь heart love"],
    ["👍", "Нравится", "палец вверх да like ok thumbs up"], ["😂", "Слёзы радости", "смех lol laugh joy"],
    ["🔥", "Огонь", "круто fire hot"], ["✨", "Искры", "волшебство звёзды sparkles magic"],
    ["🙂", "Улыбка", "смайлик smile"], ["😊", "Радость", "улыбка smile happy"],
    ["😉", "Подмигивание", "wink"], ["😍", "Влюблённость", "сердечки любовь love eyes"],
    ["😘", "Поцелуй", "kiss"], ["😎", "Очки", "круто cool sunglasses"],
    ["🤔", "Задумчивость", "думаю thinking"], ["🫡", "Принято", "есть salute"],
    ["😅", "Неловкость", "смех sweat"], ["🙃", "Ирония", "улыбка upside down"],
    ["😢", "Грусть", "слеза sad"], ["😭", "Плач", "слёзы cry"],
    ["😡", "Злость", "сердитый angry"], ["😱", "Ужас", "крик scream"],
    ["🤯", "Взрыв мозга", "шок mind blown"], ["😴", "Сон", "спать sleep"],
    ["🥳", "Праздник", "вечеринка party"], ["💀", "Череп", "skull"],
    ["👋", "Привет", "пока wave hello"], ["👏", "Аплодисменты", "хлопки clap"],
    ["👌", "Хорошо", "окей ok"], ["👎", "Не нравится", "палец вниз dislike thumbs down"],
    ["🙏", "Спасибо", "пожалуйста thanks pray"], ["🤝", "Рукопожатие", "договорились handshake"],
    ["💪", "Сила", "мышцы strong"], ["🤞", "Удача", "пальцы crossed fingers"],
    ["👀", "Глаза", "смотрю eyes"], ["💜", "Фиолетовое сердце", "purple heart"],
    ["💚", "Зелёное сердце", "green heart"], ["🧡", "Оранжевое сердце", "orange heart"],
    ["💙", "Синее сердце", "blue heart"], ["💔", "Разбитое сердце", "broken heart"],
    ["🐱", "Кот", "кошка котик cat"], ["🐶", "Собака", "пёс собачка dog"],
    ["🐧", "Пингвин", "penguin linux"], ["🐼", "Панда", "panda"],
    ["🐺", "Волк", "wolf"], ["🐍", "Змея", "snake python"],
    ["🦀", "Краб", "crab rust"], ["🐢", "Черепаха", "turtle"],
    ["🌸", "Сакура", "весна цветок blossom"], ["🌲", "Ёлка", "дерево лес tree"],
    ["🌞", "Солнце", "утро sun"], ["🌙", "Луна", "ночь moon"],
    ["❄️", "Снежинка", "зима снег snow"], ["⚡", "Молния", "гром lightning"],
    ["🌈", "Радуга", "rainbow"], ["⭐", "Звезда", "star"],
    ["☕", "Кофе", "чашка coffee"], ["🍵", "Чай", "tea"],
    ["🍕", "Пицца", "еда pizza"], ["🎂", "Торт", "день рождения cake birthday"],
    ["🎉", "Хлопушка", "праздник поздравляю party"], ["🎁", "Подарок", "gift present"],
    ["🚀", "Ракета", "запуск rocket launch"], ["🎮", "Игра", "игры геймпад game"],
    ["🎵", "Музыка", "нота music"], ["🎧", "Наушники", "звук headphones"],
    ["💻", "Ноутбук", "компьютер laptop pc"], ["🐛", "Ошибка", "баг bug"],
    ["💡", "Идея", "лампочка idea"], ["📌", "Булавка", "закрепить pin"],
    ["✅", "Готово", "да галочка check done"], ["❌", "Крестик", "нет ошибка cross"],
    ["⚠️", "Внимание", "предупреждение warning"], ["💯", "Сто", "процент hundred"]
];

function emoji(input) {
    const normal = text => text.toLowerCase().replace(/ё/g, "е");
    const words = normal(input.trim()).split(/\s+/);
    return symbols.filter(entry => {
        const terms = normal(entry.join(" "));
        return words.every(word => terms.includes(word));
    }).map(entry => ({ symbol: entry[0], title: entry[1], copy: entry[0], detail: "Скопировать эмодзи" }));
}
