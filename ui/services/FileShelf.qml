pragma ComponentBehavior: Bound
import QtQml

// One temporary list per shell process. No file content is read or copied here.
QtObject {
    id: shelf
    readonly property int capacity: 48
    property var entries: []
    property string issue: ""
    property bool sending: false

    function localEntry(value: var): var {
        const url = String(value);
        if (!url.startsWith("file:///") || url.length > 12288 || /[?#]/.test(url)) return null;
        try {
            const path = decodeURIComponent(url.slice(7)).replace(/\/+$/, "");
            if (!path || path.startsWith("//") || /[\x00-\x1f\x7f]/.test(path)) return null;
            const parts = path.split("/");
            if (parts.includes(".") || parts.includes("..")) return null;
            const uri = "file://" + parts.map(s => encodeURIComponent(s)).join("/");
            return {uri:uri, name:parts.pop(), directory:parts.join("/") || "/"};
        } catch (e) {
            return null;
        }
    }

    function add(urls: var): bool {
        const added = [];
        const seen = new Set(entries.map(it => it.uri));
        let skipped = 0;
        for (const url of urls) {
            if (seen.size >= capacity) break;
            const item = localEntry(url);
            if (!item || seen.has(item.uri)) {
                skipped++;
                continue;
            }
            added.push(item);
            seen.add(item.uri);
        }
        issue = added.length + skipped < urls.length ? "Полка заполнена · до " + capacity + " файлов"
            : !added.length ? "Нужны новые локальные файлы или папки" : skipped ? "Пропущено · " + skipped : "";
        if (!added.length) return false;
        entries = added.concat(entries);
        return true;
    }

    function remove(uri: string): void {
        entries = entries.filter(it => it.uri !== uri);
        issue = "";
    }

    function clear(): void {
        entries = [];
        issue = "";
    }
}
