.pragma library
.import "../i18n/Tr.js" as Tr

// Grammar limited to decimal numbers, signed atoms and binary arithmetic.
// No script interpreter, property lookups or calls into the host.
function calculate(input) {
    const source = input.trim().replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/").replace(/−/g, "-");
    if (!source) return { error: Tr.t("launcherTools.calculatorExample") };
    if (source.length > 256) return { error: Tr.t("launcherTools.too") };
    const tokens = source.match(/\d+(?:\.\d+)?|\.\d+|\S/g);
    let index = 0;
    function checked(value) {
        if (!Number.isFinite(value) || Math.abs(value) > 9007199254740991)
            throw Tr.t("launcherTools.outOfRange");
        return value;
    }
    function atom() {
        const token = tokens[index++];
        if (token === "+" || token === "-") return token === "-" ? -atom() : atom();
        if (token === "(") {
            const value = sum();
            if (tokens[index++] !== ")") throw Tr.t("launcherTools.missingParenthesis");
            return value;
        }
        if (!token || !/^[\d.]+$/.test(token) || token === ".") throw Tr.t("launcherTools.expectedNumber");
        return checked(Number(token));
    }
    function product() {
        let result = atom();
        while (tokens[index] === "*" || tokens[index] === "/") {
            const op = tokens[index++];
            const value = atom();
            if (op === "/" && value === 0) throw Tr.t("launcherTools.divisionByZero");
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
        if (index !== tokens.length) throw Tr.t("launcherTools.checkActions");
        const text = String(Number.isInteger(value) ? value : Number(value.toPrecision(15)));
        return { title: text, copy: text, detail: Tr.t("launcherTools.copyResult"), symbol: "=" };
    } catch (error) {
        return { error: String(error) };
    }
}

// A small, searchable local vocabulary. First items are also the empty-query defaults.
const symbols = [
    ["🦊", Tr.t("emoji.fox"), Tr.t("emojiKeywords.foxHoshira")], ["❤️", Tr.t("emoji.heart"), Tr.t("emojiKeywords.heartLove")],
    ["👍", Tr.t("emoji.like"), Tr.t("emojiKeywords.upLikeOkThumbsUp")], ["😂", Tr.t("launcherTools.joyTears"), Tr.t("emojiKeywords.lolLaughJoy")],
    ["🔥", Tr.t("emoji.fire"), Tr.t("emojiKeywords.fireHot")], ["✨", Tr.t("emoji.sparkles"), Tr.t("emojiKeywords.sparklesMagic")],
    ["🙂", Tr.t("emoji.smile"), Tr.t("emojiKeywords.smile")], ["😊", Tr.t("emoji.joy"), Tr.t("emojiKeywords.smileHappy")],
    ["😉", Tr.t("emoji.wink"), "wink"], ["😍", Tr.t("emoji.inLove"), Tr.t("emojiKeywords.loveEyes")],
    ["😘", Tr.t("emoji.kiss"), "kiss"], ["😎", Tr.t("emoji.glasses"), Tr.t("emojiKeywords.coolSunglasses")],
    ["🤔", Tr.t("emoji.thinking"), Tr.t("emojiKeywords.thinking")], ["🫡", Tr.t("emoji.accepted"), Tr.t("emojiKeywords.existsSalute")],
    ["😅", Tr.t("emoji.awkward"), Tr.t("emojiKeywords.sweat")], ["🙃", Tr.t("emoji.irony"), Tr.t("emojiKeywords.upsideDown")],
    ["😢", Tr.t("emoji.sadness"), Tr.t("emojiKeywords.sad")], ["😭", Tr.t("emoji.crying"), Tr.t("emojiKeywords.cry")],
    ["😡", Tr.t("emoji.angry"), Tr.t("emojiKeywords.angry")], ["😱", Tr.t("emoji.terrified"), Tr.t("emojiKeywords.scream")],
    ["🤯", Tr.t("launcherTools.mindBlown"), Tr.t("emojiKeywords.mindBlown")], ["😴", Tr.t("common.sleep"), Tr.t("emojiKeywords.sleep")],
    ["🥳", Tr.t("emoji.celebration"), Tr.t("emojiKeywords.party")], ["💀", Tr.t("emoji.skull"), "skull"],
    ["👋", Tr.t("emoji.hello"), Tr.t("emojiKeywords.waveHello")], ["👏", Tr.t("emoji.applause"), Tr.t("emojiKeywords.clap")],
    ["👌", Tr.t("emoji.okay"), Tr.t("emojiKeywords.okayKeywords")], ["👎", Tr.t("launcherTools.dislike"), Tr.t("emojiKeywords.downDislikeThumbsDown")],
    ["🙏", Tr.t("emoji.thanks"), Tr.t("emojiKeywords.thanksPray")], ["🤝", Tr.t("emoji.handshake"), Tr.t("emojiKeywords.handshake")],
    ["💪", Tr.t("emoji.strength"), Tr.t("emojiKeywords.strong")], ["🤞", Tr.t("emoji.luck"), Tr.t("emojiKeywords.crossedFingers")],
    ["👀", Tr.t("emoji.eyes"), Tr.t("emojiKeywords.eyes")], ["💜", Tr.t("launcherTools.purpleHeart"), "purple heart"],
    ["💚", Tr.t("launcherTools.greenHeart"), "green heart"], ["🧡", Tr.t("launcherTools.orangeHeart"), "orange heart"],
    ["💙", Tr.t("launcherTools.blueHeart"), "blue heart"], ["💔", Tr.t("launcherTools.brokenHeart"), "broken heart"],
    ["🐱", Tr.t("emoji.cat"), Tr.t("emojiKeywords.cat")], ["🐶", Tr.t("emoji.dog"), Tr.t("emojiKeywords.dog")],
    ["🐧", Tr.t("emoji.penguin"), "penguin linux"], ["🐼", Tr.t("emoji.panda"), "panda"],
    ["🐺", Tr.t("emoji.wolf"), "wolf"], ["🐍", Tr.t("emoji.snake"), "snake python"],
    ["🦀", Tr.t("emoji.crab"), "crab rust"], ["🐢", Tr.t("emoji.turtle"), "turtle"],
    ["🌸", Tr.t("emoji.cherryBlossom"), Tr.t("emojiKeywords.blossom")], ["🌲", Tr.t("emoji.christmasTree"), Tr.t("emojiKeywords.tree")],
    ["🌞", Tr.t("emoji.sun"), Tr.t("emojiKeywords.sun")], ["🌙", Tr.t("emoji.moon"), Tr.t("emojiKeywords.moon")],
    ["❄️", Tr.t("emoji.snowflake"), Tr.t("emojiKeywords.snow")], ["⚡", Tr.t("emoji.lightning"), Tr.t("emojiKeywords.lightning")],
    ["🌈", Tr.t("emoji.rainbow"), "rainbow"], ["⭐", Tr.t("emoji.star"), "star"],
    ["☕", Tr.t("emoji.coffee"), Tr.t("emojiKeywords.coffee")], ["🍵", Tr.t("emoji.tea"), "tea"],
    ["🍕", Tr.t("emoji.pizza"), Tr.t("emojiKeywords.pizza")], ["🎂", Tr.t("emoji.cake"), Tr.t("emojiKeywords.dayCakeBirthday")],
    ["🎉", Tr.t("emoji.party"), Tr.t("emojiKeywords.celebration")], ["🎁", Tr.t("emoji.gift"), "gift present"],
    ["🚀", Tr.t("emoji.rocket"), Tr.t("emojiKeywords.launchRocketLaunch")], ["🎮", Tr.t("common.game"), Tr.t("emojiKeywords.gamesGame")],
    ["🎵", Tr.t("common.music"), Tr.t("emojiKeywords.music")], ["🎧", Tr.t("common.headphones"), Tr.t("emojiKeywords.soundHeadphones")],
    ["💻", Tr.t("emoji.laptop"), Tr.t("emojiKeywords.laptopPc")], ["🐛", Tr.t("common.error"), Tr.t("emojiKeywords.bug")],
    ["💡", Tr.t("emoji.idea"), Tr.t("emojiKeywords.idea")], ["📌", Tr.t("emoji.pin"), Tr.t("emojiKeywords.pinPin")],
    ["✅", Tr.t("common.done"), Tr.t("emojiKeywords.checkDone")], ["❌", Tr.t("emoji.cross"), Tr.t("emojiKeywords.noErrorCross")],
    ["⚠️", Tr.t("emoji.warning"), Tr.t("emojiKeywords.warningWarning")], ["💯", Tr.t("emoji.hundred"), Tr.t("emojiKeywords.hundred")]
];

function emoji(input) {
    const normal = text => text.toLowerCase().replace(/ё/g, "е");
    const words = normal(input.trim()).split(/\s+/);
    return symbols.filter(entry => {
        const terms = normal(entry.join(" "));
        return words.every(word => terms.includes(word));
    }).map(entry => ({ symbol: entry[0], title: entry[1], copy: entry[0], detail: Tr.t("launcherTools.copyEmoji") }));
}
