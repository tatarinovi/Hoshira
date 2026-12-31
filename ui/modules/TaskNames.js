.import "../i18n/Tr.js" as Tr
// Keep document titles in tooltips. Quickshell hosts several distinct windows,
// and Steam game ids often have no matching desktop entry.
function label(appId, title, desktopName, id) {
    const windowName = (title || "").trim()
    if (/^(org\.quickshell|quickshell|steam_app_[0-9]+)$/i.test(appId)
            && windowName && windowName !== appId)
        return windowName
    return desktopName || appId.split(".").pop() || windowName || Tr.t("taskNames.window") + id
}
