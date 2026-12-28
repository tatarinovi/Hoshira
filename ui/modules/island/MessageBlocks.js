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

// The only navigation allowed from a conversation is a direct web URL.
// Reject credentials, local paths, hidden whitespace and backslashes.
function webLink(value) {
    return /^https?:\/\/[^\s\\/?#@<>:]+(?::\d{1,5})?(?:[/?#][^\s\\<>]*)?$/i.test(value)
        && !/[\u0000-\u001f\u007f-\u009f]/.test(value)
}

// Input is Qt's serialized rich document, never user HTML. Change only markup,
// preserving the escaped text, list numbering and selection across paragraphs.
function styleDocument(html, style) {
    let first = true
    let link = false
    let heading = 0
    const mono = style.mono.replace(/[^\w .\-\u0400-\u04ff]/g,"") || "monospace"
    return html.replace(/<\/?[A-Za-z][^>]*>/g, tag => {
        if (/^<img\b/i.test(tag)) return ""
        if (tag.startsWith("<a ")) {
            const href = tag.match(/ href="([^"]+)"/)
            link = !!href && webLink(href[1])
            return link ? '<a href="' + href[1] + '">' : ""
        }
        if (tag === "</a>") {
            const close = link
            link = false
            return close ? tag : ""
        }
        if (/^<\/h[1-6]>/.test(tag)) heading = 0
        const block = tag.match(/^<(p|li|h[1-6])\b/)
        if (block) {
            heading = Number(block[1][1]) || 0
            const gap = first ? 0 : heading ? 14 : block[1] === "li" ? 4 : 10
            first = false
            tag = tag.replace(/margin-top:\s*\d+px;/g,"margin-top:" + gap + "px;")
                .replace(/margin-bottom:\s*\d+px;/g,"margin-bottom:0px;")
        }
        if (!block && !tag.startsWith("<span ")) return tag
        return tag.replace(/style="([^"]*)"/g, (_, css) => {
            const code = /font-family:/.test(css) && !css.includes("'sans-serif'")
            css = css.replace(/(?:font-family|font-size|font-weight|color|text-decoration):[^;]+;/g,"")
                + (/font-weight:/.test(css) ? "font-weight:550;" : "")
            if (heading) css += "font-size:" + (style.size + (heading === 1 ? 5 : heading === 2 ? 3 : 1)) + "px;font-weight:600;"
            if (code) css += "font-family:'" + mono + "';font-size:" + (style.size - 1)
                + "px;background-color:" + style.fill + ";color:" + style.ink + ";"
            if (link) css += "color:" + style.link + ";text-decoration:underline;"
            return 'style="' + css + '"'
        })
    })
}
