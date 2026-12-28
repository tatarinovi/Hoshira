// Disable image syntax and inline HTML before passing prose to Qt's Markdown
// renderer. No remote or local resources are loaded from conversation text.
function prose(text) {
    return text.replace(/</g,"&lt;")
        .replace(/!\[([^\[\]\n]*)\]\([^()\n]*\)/g,"$1")
        .replace(/!(?=\[)/g,"&#33;");
}
// A closing fence can still become code until a newline seals it.
function splitBlocks(value, cache) {
    const reuse = cache.prefix && value.startsWith(cache.prefix)
    let offset = reuse ? cache.prefix.length : 0
    const result = reuse ? cache.blocks.slice() : []
    if (!reuse) {
        cache.prefix = ""
        cache.blocks = []
    }
    let sealed = offset
    let count = result.length
    let lines = [];
    let fence = "";
    let language = "";
    function flush() {
        const text = lines.join("\n");
        if (fence) result.push({code:true,text:text,language:language});
        else if (text.trim()) result.push({code:false,text:prose(text)});
        lines = [];
    }
    for (const raw of value.slice(offset).split("\n")) {
        offset += raw.length + 1
        const line = offset <= value.length && raw.endsWith("\r") ? raw.slice(0,-1) : raw
        const match = line.match(/^ {0,3}(`{3,}|~{3,})(.*)$/);
        if (!match) lines.push(line);
        else if (!fence) {
            flush();
            fence = match[1];
            language = match[2].trim().split(/\s/)[0];
        } else if (match[1].startsWith(fence) && !match[2].trim()) {
            flush();
            fence = "";
            if (offset <= value.length) {
                sealed = offset
                count = result.length
            }
        } else lines.push(line);
    }
    // Open fences are common during streaming.
    flush();
    if (sealed > cache.prefix.length) {
        cache.prefix = value.slice(0, sealed)
        cache.blocks = result.slice(0, count)
    }
    return result;
}
