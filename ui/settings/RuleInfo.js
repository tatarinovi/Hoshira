.pragma library

function exact(id) {
    return id ? "^" + id.replace(/[.*+?^$()|[\]{}\\]/g, "\\$&") + "$" : "";
}

// Decode only exact literal matchers, never infer an app from a general regexp.
function literal(pattern) {
    if (!pattern || !pattern.startsWith("^") || !pattern.endsWith("$")) return "";
    const id = pattern.slice(1,-1).replace(/\\(.)/g,"$1");
    return exact(id) === pattern ? id : "";
}

function matchesId(row,id) {
    return !row.readonly && !!id && (row.matches ?? [row]).some(c => !c.title && literal(c.app) === id);
}

function summary(row) {
    if (row.readonly) return "Сложное условие · только чтение";
    const parts = [];
    if (row.matches?.length > 1) parts.push("Условия " + row.matches.length);
    if (row.excludes?.length) parts.push("Исключения " + row.excludes.length);
    if (row.workspace || row.output) parts.push(row.workspace || row.output);
    if (row.fullscreen) parts.push("Во весь экран");
    else if (row.maximized) parts.push("Развернуть");
    else if (row.floating != null) parts.push(row.floating ? "Плавающее" : "В колонке");
    if (row.width || row.height) parts.push((row.width ?? "—") + " × " + (row.height ?? "—"));
    if (row.opacity != null) parts.push(Math.round(row.opacity*100) + "%");
    if (row.radius != null) parts.push("Радиус " + row.radius + " px");
    if (row.title) parts.push(literal(row.title) || row.title);
    return parts.join(" · ") || "Другие параметры";
}

function mode(row) {
    return row.fullscreen ? "fullscreen" : row.maximized ? "maximized" : row.floating ? "floating"
        : row.floating === false ? "column" : "auto";
}

function setMode(mode) {
    return {floating:mode === "auto" ? null : mode === "floating",
            maximized:mode === "auto" ? null : mode === "maximized",
            fullscreen:mode === "auto" ? null : mode === "fullscreen"};
}
