.pragma library
.import "ru/ui.js" as Russian

// Synchronous lookup also works before Core connects and in the SDDM greeter.
var catalog = Russian
var localeName = catalog.localeName
var language = catalog.language

function t(key) {
    return catalog.messages[key] ?? Russian.messages[key] ?? key;
}

function count(key, value) {
    const translated = catalog.messages[key + "." + catalog.plural(value)];
    const template = translated ?? Russian.messages[key + "." + Russian.plural(value)] ?? key;
    return template.replace(/%n/g, String(value));
}
