.pragma library
.import "../i18n/Tr.js" as Tr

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
    if (row.readonly) return Tr.t("ruleInfo.only");
    const parts = [];
    if (row.matches?.length > 1) parts.push(Tr.t("common.conditionsPrefix") + row.matches.length);
    if (row.excludes?.length) parts.push(Tr.t("ruleInfo.exceptions") + row.excludes.length);
    if (row.workspace || row.output) parts.push(row.workspace || row.output);
    if (row.fullscreen) parts.push(Tr.t("common.entireScreen"));
    else if (row.maximized) parts.push(Tr.t("common.maximized"));
    else if (row.floating != null) parts.push(row.floating ? Tr.t("common.floating") : Tr.t("common.column"));
    if (row.width || row.height) parts.push((row.width ?? "—") + " × " + (row.height ?? "—"));
    if (row.opacity != null) parts.push(Math.round(row.opacity*100) + "%");
    if (row.radius != null) parts.push(Tr.t("ruleInfo.radius") + row.radius + " px");
    if (row.title) parts.push(literal(row.title) || row.title);
    return parts.join(" · ") || Tr.t("ruleInfo.parameters");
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
